# Plattformen

Welche Geräte die App unterstützt, wie sie dorthin kommt und was davon schon veröffentlicht ist. English: [Platforms](../en/platforms.md).

Stand: Die App ist in Entwicklung. Nach jeder Änderung entsteht eine unterschriebene Testversion unter [Releases](https://github.com/VectoDE/linefm-radio-app/releases). In keinem Store ist sie bisher veröffentlicht. Die automatischen Abläufe für die Stores (Workflows) sind fertig, liefen aber noch nie mit echten Store-Konten ([Store-Pipelines](../stores-pipelines.md#bekannte-grenzen-offen)).

## Übersicht

`X.Y.Z` steht für die Versionsnummer. Für Linux gibt es mehrere Formate: Ein AppImage ist eine einzelne Datei, die ohne Installation startet; `.deb` und `.rpm` sind Installationspakete für gängige Linux-Systeme; Snap und Flatpak sind App-Stores für Linux. Die `.yml`-Namen bezeichnen die Abläufe auf GitHub, die das jeweilige Paket bauen oder hochladen.

| Plattform | Vertriebsweg | Formate | Desktop-Updater | Stand |
|---|---|---|---|---|
| Android | GitHub Releases; Google Play über `store-google.yml` (Spur `internal` oder `alpha`) | `linefm-radio-X.Y.Z-android.apk` zum direkten Installieren, `.aab` nur für Stores | nein | APK als Vorabversion; Google Play vorbereitet, noch kein Konto |
| Windows | GitHub Releases; Microsoft Store über `store-microsoft.yml` (nur Endversionen) | `-windows-x64-setup.exe` (empfohlen), `.msix`, `.zip` ohne Installation | nur Setup-EXE, und nur wenn eingeschaltet | Vorabversionen; Microsoft Store vorbereitet, noch kein Konto |
| macOS | GitHub Releases | `-macos-setup.dmg`, `-macos.dmg`; beide unsigniert, siehe [Öffnen-Anleitung](../../packaging/macos/README.txt) | DMG, nur wenn eingeschaltet | Vorabversionen; Mac App Store bewusst zurückgestellt |
| Linux | GitHub Releases; Snap Store über `store-snap.yml` (Kanal `edge`); Flathub über `flathub-prep.yml` | `-linux-x64.AppImage`, `-setup.AppImage`, `.deb`, `.rpm`, `.tar.gz`; Snap und Flatpak über die Stores | nur Setup-AppImage, und nur wenn eingeschaltet | Vorabversionen; Snap-Build noch nie echt gelaufen; `flathub-prep.yml` bereitet nur vor und reicht nichts ein |
| Web | Selbst hosten aus den Releases; Bereitstellung über `deploy-web.yml` (Cloudflare Pages, SSH für nginx/Traefik, Plesk) | `-web.zip`, `-web-hosting.zip` mit Server-Konfiguration | nein | vorgesehen für `https://app.linefm.de`; noch kein Zielserver eingerichtet |
| iOS | App Store/TestFlight über `store-apple.yml`, nur mit `APPLE_PUBLISHING_ENABLED=true` | keine Release-Datei | nein | im Code vorbereitet (auch Widget und CarPlay), bewusst zurückgestellt, nicht veröffentlicht |

## Desktop-Updater

Den Updater gibt es nur in den direkten Downloads, ab Werk ist er aus (`config/updater.example.yaml`, `enabled: false`). Store-Builds sowie Windows-ZIP, MSIX, `tar.gz`, `.deb`, `.rpm` und das App-AppImage setzen beim Bauen immer `UPDATER_ENABLED=false`. Nur Setup-EXE, DMG und Setup-AppImage übernehmen den Wert aus der Konfiguration. Wie er arbeitet und warum er aus ist: [Desktop-Updater](desktop-updater.md).

## Funktionen je Plattform

- Android: ab Android 8.0 (API 26); Homescreen-Widget, Android Auto, Chromecast.
- Desktop (Windows, macOS, Linux): Tray-Symbol, Mini-Fenster im Vordergrund, Tastenkürzel.
- iOS: AirPlay und CarPlay sind vorbereitet, aber wie iOS selbst nicht veröffentlicht.

## Weiterlesen

- [Bauen und Starten](../BUILD-AND-RUN.md): welche Datei für welches Gerät und wie du sie öffnest.
- [Store-Pipelines](../stores-pipelines.md): Auslöser, Voraussetzungen und Reihenfolge der Store-Workflows.
- [Release-Dateien prüfen](../RELEASE-VERIFICATION.md): Signaturen, Prüfsummen, SBOM.
- [packaging/README.md](../../packaging/README.md): Installer und Store-Pakete im Repository.
- [Hosting-Überblick](../hosting-overview.md): Web-Version selbst betreiben.
