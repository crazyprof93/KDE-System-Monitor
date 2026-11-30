# KDE-System-Monitor

Plasmoid, das die Auslastung physischer CPU-Kerne (2x Xeon), RAM und VRAM
in der Kontrollleiste anzeigt.

## Kompatibilitaet

Das Widget unterstuetzt Plasma 5 (z. B. Debian 12) und Plasma 6 (z. B.
Debian 13). Versionsabhaengig sind nur `metadata.plasma*.json` und
`contents/ui/main.plasma*.qml`; Repraesentationen und `collect.py` sind
gemeinsam.

`./install.sh` erkennt die Plasma-Version automatisch (`kpackagetool6`
bzw. `kpackagetool5`), baut das passende Paket in einem Tempdir und
installiert bzw. aktualisiert es. Eine veraltete Installation im alten
KPackage-Format wird dabei entfernt.
