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

MISSING=()

if ! command -v python3 >/dev/null 2>&1; then
    MISSING+=(python3)
fi

if ! command -v kpackagetool5 >/dev/null 2>&1; then
    MISSING+=(kpackagetool5)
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
}

install_missing

if ! command -v nvidia-smi >/dev/null 2>&1; then
    echo "Hinweis: nvidia-smi nicht gefunden. Die VRAM-Anzeige wird nicht funktionieren."
fi

# Hilfsfunktion: Befehle als Desktop-Benutzer ausfuehren (falls mit sudo gestartet wurde)
run_as_user() {
    if [ "$EUID" -eq 0 ]; then
        sudo -u "$ACTUAL_USER" "$@"
    else
        "$@"
    fi
}

# Lade DISPLAY, XAUTHORITY und DBUS_SESSION_BUS_ADDRESS aus der laufenden plasmashell-Umgebung
load_session_env() {
    local pid
    pid=$(pgrep -u "$ACTUAL_USER" -x plasmashell | head -n1)
    if [ -n "$pid" ] && [ -r "/proc/$pid/environ" ]; then
        while IFS='=' read -r key value; do
            case "$key" in
                DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS)
                    export "$key=$value"
                    ;;
            esac
        done < <(tr '\0' '\n' < "/proc/$pid/environ" | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS)=')
    fi
}

if run_as_user kpackagetool5 -t Plasma/Applet --list 2>/dev/null | grep -q '^com.kai.xeonsysmon$'; then
    echo "Aktualisiere Plasmoid ..."
    run_as_user kpackagetool5 -t Plasma/Applet --upgrade "$PKG_DIR"
else
    echo "Installiere Plasmoid ..."
    run_as_user kpackagetool5 -t Plasma/Applet --install "$PKG_DIR"
fi

if [ "$RESTART" = true ]; then
    if pgrep -u "$ACTUAL_USER" -x plasmashell >/dev/null 2>&1; then
        echo "Starte plasmashell neu, damit die Ansicht aktualisiert wird ..."

        load_session_env

        # Fallback-Werte, falls die laufende plasmashell-Umgebung nicht ausgelesen werden kann
        [ -z "$DBUS_SESSION_BUS_ADDRESS" ] && export DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u "$ACTUAL_USER")/bus"
        [ -z "$DISPLAY" ] && export DISPLAY=":0"
        [ -z "$XAUTHORITY" ] && export XAUTHORITY="$USER_HOME/.Xauthority"

        if [ "$EUID" -eq 0 ]; then
            sudo -u "$ACTUAL_USER" \
                env DBUS_SESSION_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS" \
                    DISPLAY="$DISPLAY" \
                    XAUTHORITY="$XAUTHORITY" \
                    kquitapp5 plasmashell || true
            sleep 1
            sudo -u "$ACTUAL_USER" \
                env DBUS_SESSION_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS" \
                    DISPLAY="$DISPLAY" \
                    XAUTHORITY="$XAUTHORITY" \
                    bash -c 'nohup plasmashell --replace >/dev/null 2>&1 &'
        else
            kquitapp5 plasmashell || true
            sleep 1
            nohup plasmashell --replace >/dev/null 2>&1 &
        fi
        echo "plasmashell wird im Hintergrund neu gestartet."
    else
        echo "plasmashell laeuft nicht. Bitte melde dich ab/an, um das Widget zu verwenden."
    fi
else
    echo "Fertig. Fuege 'Xeon System Monitor' der Kontrollleiste hinzu oder starte plasmashell neu."
fi
