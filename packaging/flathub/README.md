# Flathub

Quellmanifest: `flatpak-flutter.yml`. Daraus erzeugt [flatpak-flutter](https://github.com/TheAppgineer/flatpak-flutter) (0.15.0, Abhängigkeiten in `requirements-flatpak-flutter.txt` mit Hashes) das Flathub-Manifest `de.linefm.app.yml` samt `generated/sources/pubspec.json` und Flutter-SDK-Modul. Metainfo: `linux/de.linefm.app.metainfo.xml` (AppStream, der Build installiert sie nach `share/metainfo/`).

## Build aus dem Quellcode

Flathub baut ohne Netz aus dem Quellcode. Das Manifest holt deshalb kein vorgebautes Archiv mehr, sondern den App-Quellcode am Release-Commit, das Flutter-SDK in der Version aus `.fvmrc` und alle Dart-Pakete als festgelegte Quellen. `tool/flathub_manifest.py` setzt Commit und Tag ein und bricht ab, wenn die Flutter-Version im Manifest nicht zu `.fvmrc` passt. Cargo-Quellen braucht es nicht: die Rust-Brücke nutzt nur `smtc_windows` (Windows).

- `flatpak-check.yml` erzeugt die Quellen für jeden betroffenen Änderungsvorschlag und baut mit `flatpak-builder` im offiziellen Container ohne Netz, danach LGPL-, Updater- und Lizenzprüfung.
- `flathub-prep.yml` macht dasselbe für einen Release-Tag und legt Manifest, Quellen und Einreichungsvorlage als Artefakt ab.
- Lokal (Linux mit Docker): siehe Kopf von `flatpak-flutter.yml`.

Offen: Ob jedes Flutter-Plugin ohne Netz baut, zeigt erst der erste CI-Lauf. Plugins, die beim CMake-Lauf etwas nachladen (z. B. ein natives SDK), brauchen einen Eintrag als zusätzliche Quelle (bei flatpak-flutter `foreign.json`).

## Ehrliche Einschätzung: proprietäre App auf Flathub

LINEFM Radio steht unter einer proprietären Lizenz (`LicenseRef-proprietary`). Stand der Flathub-Dokumentation (abgerufen am 19.11.2026):

- "All content hosted on Flathub must allow legal redistribution." Proprietäre Apps sind erlaubt, wenn Flathub sie weitergeben darf. Das muss der Rechteinhaber ausdrücklich erlauben.
- Nicht weitergebbare Quellen müssen den Quelltyp `extra-data` nutzen (Download beim Nutzer). Reicht der Entwickler die App selbst ein, ist das in der Regel nicht nötig, weil die Weitergabe damit implizit erlaubt ist.
- Source-available-Software muss vollständig aus Quellcode gebaut werden, Ausnahmen gibt es nur für bekannte Hersteller. Das Manifest baut deshalb aus dem Quellcode (Abschnitt oben); ein Binär-Tarball wird nicht mehr eingereicht. Voraussetzung bleibt ein öffentlich erreichbares Repository.
- Für die Lizenz verlangt Flathub `LicenseRef-proprietary` mit Link auf den Lizenztext: `<project_license>LicenseRef-proprietary=https://...</project_license>`. Das steht in der Metainfo und verweist auf https://app.linefm.de/license/en/. Das Manifest installiert `LICENSE` und die LGPL/GPL-Texte nach `/app/share/licenses/de.linefm.app/`.
- Die Domain `linefm.de` wird über einen DNS-TXT-Eintrag `_flathub.linefm.de` mit dem Token aus dem Developer Portal bestätigt (App-ID `de.linefm.app`). Das erledigt, wer den DNS-Zugang hat, Schritte in [docs/FLATHUB-DOMAIN-VERIFICATION.md](../../docs/FLATHUB-DOMAIN-VERIFICATION.md).
- Runtimes müssen zum Einreichungszeitpunkt aktuell sein. Das Manifest nutzt `org.gnome.Platform//50`, vor der Einreichung auf die dann neueste Version prüfen (`flatpak remote-info flathub org.gnome.Platform`).
- Metainfo muss validieren (`flatpak run org.flathub.flatpak-builder-lint appstream <datei>`), mindestens einen Screenshot, `releases`, `content_rating` (OARS 1.1) und `developer` enthalten. Screenshot-URLs sind Platzhalter (TODO LineFM Studios).

Quellen:
- https://docs.flathub.org/docs/for-app-authors/requirements
- https://docs.flathub.org/docs/for-app-authors/metainfo-guidelines

Wenn Flathub ablehnt, bleiben Snap Store und der GitHub-Release-Tarball. Rechtlich ersetzt das keinen Anwalt.

## Berechtigungen und Architektur

- `finish-args` ohne Busnamen für Mitteilungen: die App verschickt keine Desktop-Mitteilungen. `--talk-name=org.kde.StatusNotifierWatcher` bleibt für das Tray-Symbol (es gibt kein Portal dafür), `--share=ipc` für den X11-Rückfall. Begründungen stehen im Manifest.
- `flathub.json` beschränkt den Build auf `x86_64`, weil CI nur diese Architektur baut und prüft.

## libmpv

`media_kit_libs_linux` nutzt die System-libmpv. Weder die GNOME-Runtime noch die Freedesktop-Runtime liefern sie, deshalb baut das Manifest libass, FFmpeg, libplacebo und mpv als Module. Den Build prüft `flatpak-check.yml` in CI. Versionen sind per SHA256 bzw. Commit gepinnt.

## Update-Ablauf

1. Release `vX.Y.Z` startet `flathub-prep.yml`.
2. Der Workflow setzt Tag und Commit in `flatpak-flutter.yml` ein, erzeugt mit flatpak-flutter `de.linefm.app.yml` und die Offline-Quellen und legt alles mit Einreichungsvorlage als Artefakt `flathub-manifest-<version>` ab.
3. Vor der Einreichung prüfen: Runtime noch unterstützt (`flatpak remote-info flathub org.gnome.Platform//50`, Liste der ausgelaufenen Runtimes), echte Screenshots, Release-Eintrag in der Metainfo.
4. Einreichung: Änderungsvorschlag gegen `flathub/flathub` (Branch `new-pr`), danach pflegt ein eigenes Repo `flathub/de.linefm.app` das Manifest.
