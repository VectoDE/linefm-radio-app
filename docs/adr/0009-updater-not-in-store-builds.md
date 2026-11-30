# ADR 0009: Updater nur in Direktdownloads, nicht in Store-Builds

Status: angenommen
Quelle: Entscheidung des Inhabers vom 26.11.2026; Microsoft Store Policies 10.2.2, Apple App Review Guidelines 2.4.5 und 2.5.2, Flathub-Anforderungen

## Kontext

Die App kann sich in den Direktdownloads (Windows-Setup, macOS-DMG) selbst aktualisieren. Die Stores verbieten das oder verlangen Updates über den Store: Microsoft Store 10.2.2, Apple 2.4.5 und 2.5.2 (kein eigener Updater, kein nachgeladener Code), Snap und Flathub aktualisieren über ihre eigene Paketquelle. Ein bloß versteckter Updater würde trotzdem als Code im Paket stehen.

## Entscheidung

- Der Updater hängt am Bauwert `UPDATER_ENABLED`. Der Standard ist `false`. Nur die Jobs für Direktdownloads dürfen ihn auf `true` setzen.
- Jeder Store-Build setzt `--dart-define=UPDATER_ENABLED=false` ausdrücklich (App Store, Mac App Store, Microsoft Store, Snap). Das Flathub-Paket nutzt das Linux-Archiv des Releases, das `build.yml` mit dem Schalter auf `false` baut. In `build.yml` tragen außerdem Android (APK, AAB), Web, iOS, Windows-ZIP/MSIX und Linux-Archiv den Schalter; nur Windows-Setup, macOS-DMG und Setup-AppImage werden mit dem Wert aus `config/updater.yaml` neu gebaut. Linux-Pakete verweisen auf die Release-Seite.
- Der Code ist so geschrieben, dass er bei `false` aus dem Programm entfernt wird (Tree-Shaking), er ist nicht nur ausgeblendet.
- Die CI erzwingt das mit `tool/check_store_updater.py`: statisch (Store-Workflows und Packaging setzen den Wert nie auf `true`, jeder `flutter build` der Store-Workflows, von `snapcraft.yaml`, von `flatpak-check.yml` und die Android-, Web- und iOS-Builds in `build.yml` tragen den Schalter, die Beispielkonfiguration bleibt auf `false`) und am gebauten Paket (Suche nach Updater-Markern in AAB, APK, MSIX, iOS- und macOS-App, Windows- und Linux-Bundle sowie dem entpackten Snap).

## Folgen

- Ein Store-Build mit Updater-Code oder aktiviertem Schalter lässt die CI fehlschlagen.
- Die Marker der Paketsuche folgen den Dateinamen des Updaters. Wird der Updater umbenannt, muss die Markerliste angepasst werden.
- Der Snap wird im Job `store-snap.yml` entpackt (`unsquashfs`) und das Ergebnis durchsucht. Das Flathub-Paket selbst entsteht erst bei Flathub; geprüft wird das Linux-Bundle, aus dem das Archiv entsteht.
- Die Paketsuche ist erst mit einem echten CI-Lauf belegt; bis dahin gilt die statische Prüfung.

## Hinweis zur 16-KB-Prüfung

Die AAB wird nicht mit `bundletool dump config` auf `PAGE_ALIGNMENT_16K` geprüft: bundletool ist auf den GitHub-Runnern nicht vorinstalliert und ein Download wäre eine neue Abhängigkeit. Stattdessen prüft `tool/check_android_page_alignment.py` die ELF-Ausrichtung der Bibliotheken in AAB und APK, die APK zusätzlich mit `zipalign -v -c -P 16 4`.

## English summary

Status: accepted. The self-updater exists only in the direct downloads (Windows setup, macOS DMG). It hangs on the build value `UPDATER_ENABLED`, default `false`. Every store build (App Store, Mac App Store, Microsoft Store) sets `--dart-define=UPDATER_ENABLED=false` explicitly; Snap passes it too; the Flathub package uses the Linux release archive, which `build.yml` builds with the switch off. In `build.yml` Android (APK, AAB), web, iOS, Windows ZIP/MSIX and the Linux archive carry it as well; only the Windows setup, the macOS DMG and the setup AppImage are rebuilt with the value from `config/updater.yaml`. CI enforces this with `tool/check_store_updater.py`: statically (store workflows and packaging never set the value to `true`, every `flutter build` in the store workflows carries the switch, the example config stays `false`) and on the built package (search for updater markers in AAB, APK, MSIX, iOS and macOS app, the Windows and Linux bundles and the unpacked snap). Consequences: a store build with updater code or an enabled switch fails CI; the marker list must follow a rename of the updater; the unpacked snap is scanned in `store-snap.yml`; the Flathub package itself is only built at Flathub, so the Linux bundle it is made from is scanned instead.

16 KB check: the AAB is not checked with `bundletool dump config` because bundletool is not preinstalled on GitHub runners and a download would be a new dependency. `tool/check_android_page_alignment.py` checks the ELF alignment of the libraries in AAB and APK instead, and the APK additionally with `zipalign -v -c -P 16 4`.
