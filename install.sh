#!/bin/bash
set -e

RESTART=true
if [ "$1" == "--no-restart" ]; then
    RESTART=false
fi

SCRIPT_DIR="$(cd "$(dirname "$0")" >/dev/null 2>&1 && pwd)"
PKG_DIR="$SCRIPT_DIR/com.kai.xeonsysmon"

# Bestimme den echten Desktop-Benutzer, auch wenn mit sudo aufgerufen wurde
if [ "$EUID" -eq 0 ]; then
    if [ -z "$SUDO_USER" ]; then
        echo "Fehler: Bitte nicht direkt als root ausfuehren."
        echo "Nutze stattdessen: sudo ./install.sh"
        exit 1
    fi
    ACTUAL_USER="$SUDO_USER"
else
    ACTUAL_USER="$USER"
fi

USER_HOME=$(getent passwd "$ACTUAL_USER" | cut -d: -f6)
if [ -z "$USER_HOME" ]; then
    echo "Fehler: Benutzer '$ACTUAL_USER' nicht gefunden."
    exit 1
fi

if [ ! -d "$PKG_DIR" ]; then
    echo "Fehler: $PKG_DIR nicht gefunden."
    exit 1
fi

# Plasma-Version anhand des vorhandenen kpackagetool erkennen
if command -v kpackagetool6 >/dev/null 2>&1; then
    KPACKAGETOOL=kpackagetool6
    KQUITAPP=kquitapp6
    VARIANT=plasma6
elif command -v kpackagetool5 >/dev/null 2>&1; then
    KPACKAGETOOL=kpackagetool5
    KQUITAPP=kquitapp5
    VARIANT=plasma5
else
    KPACKAGETOOL=
fi

MISSING=()

if ! command -v python3 >/dev/null 2>&1; then
    MISSING+=(python3)
fi

if [ -z "$KPACKAGETOOL" ]; then
    MISSING+=(kpackagetool6)
fi

install_missing() {
    if [ ${#MISSING[@]} -eq 0 ]; then
        return 0
    fi
    echo "Folgende Abhaengigkeiten fehlen: ${MISSING[*]}"
    if [ "$EUID" -eq 0 ]; then
        apt-get update
        apt-get install -y "${MISSING[@]}"
    elif command -v sudo >/dev/null 2>&1; then
        echo "Versuche Installation mit sudo ..."
        sudo apt-get update
        sudo apt-get install -y "${MISSING[@]}"
    else
        echo "Bitte installiere manuell: ${MISSING[*]}"
        exit 1
    fi
    # Nach der Installation erneut erkennen
    if [ -z "$KPACKAGETOOL" ]; then
        if command -v kpackagetool6 >/dev/null 2>&1; then
            KPACKAGETOOL=kpackagetool6
            KQUITAPP=kquitapp6
            VARIANT=plasma6
        elif command -v kpackagetool5 >/dev/null 2>&1; then
            KPACKAGETOOL=kpackagetool5
            KQUITAPP=kquitapp5
            VARIANT=plasma5
        fi
    fi
}

install_missing

if [ -z "$KPACKAGETOOL" ]; then
    echo "Fehler: Weder kpackagetool6 noch kpackagetool5 gefunden."
    exit 1
fi

if ! command -v nvidia-smi >/dev/null 2>&1; then
    echo "Hinweis: nvidia-smi nicht gefunden. Die VRAM-Anzeige wird nicht funktionieren."
fi

# Paket fuer die erkannte Variante in einem Tempdir zusammenbauen
BUILD_DIR=$(mktemp -d)
trap 'rm -rf "$BUILD_DIR"' EXIT
PKG_BUILD="$BUILD_DIR/com.kai.xeonsysmon"

cp -r "$PKG_DIR" "$PKG_BUILD"
mv "$PKG_BUILD/metadata.$VARIANT.json" "$PKG_BUILD/metadata.json"
mv "$PKG_BUILD/contents/ui/main.$VARIANT.qml" "$PKG_BUILD/contents/ui/main.qml"
rm -f "$PKG_BUILD"/metadata.plasma*.json "$PKG_BUILD/contents/ui/main.plasma*.qml"

echo "Baue Plasmoid-Variante: $VARIANT"

# Hilfsfunktion: Befehle als Desktop-Benutzer ausfuehren (falls mit sudo gestartet wurde)
run_as_user() {
    if [ "$EUID" -eq 0 ]; then
        sudo -u "$ACTUAL_USER" "$@"
    else
        "$@"
    fi
}

# Lade DISPLAY, XAUTHORITY, WAYLAND_DISPLAY, XDG_RUNTIME_DIR und
# DBUS_SESSION_BUS_ADDRESS aus der laufenden plasmashell-Umgebung
load_session_env() {
    local pid
    pid=$(pgrep -u "$ACTUAL_USER" -x plasmashell | head -n1)
    if [ -n "$pid" ] && [ -r "/proc/$pid/environ" ]; then
        while IFS='=' read -r key value; do
            case "$key" in
                DISPLAY|XAUTHORITY|WAYLAND_DISPLAY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)
                    export "$key=$value"
                    ;;
            esac
        done < <(tr '\0' '\n' < "/proc/$pid/environ" | grep -E '^(DISPLAY|XAUTHORITY|WAYLAND_DISPLAY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
    fi
}

INSTALLED_DIR="$USER_HOME/.local/share/plasma/plasmoids/com.kai.xeonsysmon"
LISTED=false
if run_as_user "$KPACKAGETOOL" -t Plasma/Applet --list 2>/dev/null | grep -q '^com.kai.xeonsysmon$'; then
    LISTED=true
fi

if [ "$LISTED" = false ] && [ -d "$INSTALLED_DIR" ]; then
    # Verwaiste Installation im alten KPackage-Format (z. B. nach Plasma-5->6-Upgrade):
    # kpackagetool6 kann sie weder upgraden noch entfernen -> manuell wegraeumen
    echo "Entferne veraltete Installation ($INSTALLED_DIR) ..."
    run_as_user rm -rf "$INSTALLED_DIR"
fi

if [ "$LISTED" = true ]; then
    echo "Aktualisiere Plasmoid ..."
    run_as_user "$KPACKAGETOOL" -t Plasma/Applet --upgrade "$PKG_BUILD"
else
    echo "Installiere Plasmoid ..."
    run_as_user "$KPACKAGETOOL" -t Plasma/Applet --install "$PKG_BUILD"
fi

if [ "$RESTART" = true ]; then
    if pgrep -u "$ACTUAL_USER" -x plasmashell >/dev/null 2>&1; then
        echo "Starte plasmashell neu, damit die Ansicht aktualisiert wird ..."

        load_session_env

        # Fallback-Werte, falls die laufende plasmashell-Umgebung nicht ausgelesen werden kann
        [ -z "$DBUS_SESSION_BUS_ADDRESS" ] && export DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u "$ACTUAL_USER")/bus"
        [ -z "$XDG_RUNTIME_DIR" ] && export XDG_RUNTIME_DIR="/run/user/$(id -u "$ACTUAL_USER")"
        [ -z "$DISPLAY" ] && export DISPLAY=":0"
        [ -z "$XAUTHORITY" ] && export XAUTHORITY="$USER_HOME/.Xauthority"

        SESSION_ENV=(
            "DBUS_SESSION_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS"
            "XDG_RUNTIME_DIR=$XDG_RUNTIME_DIR"
            "DISPLAY=$DISPLAY"
            "XAUTHORITY=$XAUTHORITY"
        )
        [ -n "$WAYLAND_DISPLAY" ] && SESSION_ENV+=("WAYLAND_DISPLAY=$WAYLAND_DISPLAY")

        # Plasma 6 laeuft als systemd-User-Service; das ist der sauberste Neustart
        if [ "$VARIANT" = plasma6 ] && \
           run_as_user env "${SESSION_ENV[@]}" systemctl --user restart plasma-plasmashell.service 2>/dev/null; then
            echo "plasmashell wurde ueber systemd neu gestartet."
        else
            if [ "$EUID" -eq 0 ]; then
                sudo -u "$ACTUAL_USER" env "${SESSION_ENV[@]}" "$KQUITAPP" plasmashell || true
                sleep 1
                sudo -u "$ACTUAL_USER" env "${SESSION_ENV[@]}" \
                    bash -c 'nohup plasmashell --replace >/dev/null 2>&1 &'
            else
                env "${SESSION_ENV[@]}" "$KQUITAPP" plasmashell || true
                sleep 1
                env "${SESSION_ENV[@]}" bash -c 'nohup plasmashell --replace >/dev/null 2>&1 &'
            fi
            echo "plasmashell wird im Hintergrund neu gestartet."
        fi
    else
        echo "plasmashell laeuft nicht. Bitte melde dich ab/an, um das Widget zu verwenden."
    fi
else
    echo "Fertig. Fuege 'Xeon System Monitor' der Kontrollleiste hinzu oder starte plasmashell neu."
fi
