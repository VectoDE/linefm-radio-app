# ADR 0009: Updater nur in Direktdownloads, nicht in Store-Builds

Status: angenommen
Quelle: Entscheidung des Inhabers vom 26.11.2026; Microsoft Store Policies 10.2.2, Apple App Review Guidelines 2.4.5 und 2.5.2, Flathub-Anforderungen

## Kontext

Die App kann sich in den Direktdownloads (Windows-Setup, macOS-DMG) selbst aktualisieren. Die Stores verbieten das oder verlangen Updates über den Store: Microsoft Store 10.2.2, Apple 2.4.5 und 2.5.2 (kein eigener Updater, kein nachgeladener Code), Snap und Flathub aktualisieren über ihre eigene Paketquelle. Ein bloß versteckter Updater würde trotzdem als Code im Paket stehen.

## Entscheidung

- Der Updater hängt am Bauwert `UPDATER_ENABLED`. Der Standard ist `false`. Nur die Jobs für Direktdownloads dürfen ihn auf `true` setzen.
- Jeder Store-Build setzt `--dart-define=UPDATER_ENABLED=false` ausdrücklich (App Store, Mac App Store, Microsoft Store). Snap und Flathub bauen ohne den Wert und erhalten damit den Standard. Linux-Pakete verweisen auf die Release-Seite.
- Der Code ist so geschrieben, dass er bei `false` aus dem Programm entfernt wird (Tree-Shaking), er ist nicht nur ausgeblendet.
- Die CI erzwingt das mit `tool/check_store_updater.py`: statisch (Store-Workflows und Packaging setzen den Wert nie auf `true`, jeder `flutter build` der Store-Workflows trägt den Schalter, die Beispielkonfiguration bleibt auf `false`) und am gebauten Paket (Suche nach Updater-Markern in AAB, MSIX, iOS- und macOS-App).

## Folgen

- Ein Store-Build mit Updater-Code oder aktiviertem Schalter lässt die CI fehlschlagen.
- Die Marker der Paketsuche folgen den Dateinamen des Updaters. Wird der Updater umbenannt, muss die Markerliste angepasst werden.
- Snap-Pakete (komprimiertes squashfs) werden nicht durchsucht. Für sie gilt nur die statische Prüfung und der Standardwert.

## Hinweis zur 16-KB-Prüfung

Die AAB wird nicht mit `bundletool dump config` auf `PAGE_ALIGNMENT_16K` geprüft: bundletool ist auf den GitHub-Runnern nicht vorinstalliert und ein Download wäre eine neue Abhängigkeit. Stattdessen prüft `tool/check_android_page_alignment.py` die ELF-Ausrichtung der Bibliotheken in AAB und APK, die APK zusätzlich mit `zipalign -v -c -P 16 4`.

## English summary

Status: accepted. The self-updater exists only in the direct downloads (Windows setup, macOS DMG). It hangs on the build value `UPDATER_ENABLED`, default `false`. Every store build (App Store, Mac App Store, Microsoft Store) sets `--dart-define=UPDATER_ENABLED=false` explicitly; Snap and Flathub build without the value and get the default. CI enforces this with `tool/check_store_updater.py`: statically (store workflows and packaging never set the value to `true`, every `flutter build` in the store workflows carries the switch, the example config stays `false`) and on the built package (search for updater markers in AAB, MSIX, iOS and macOS app). Consequences: a store build with updater code or an enabled switch fails CI; the marker list must follow a rename of the updater; Snap packages (compressed squashfs) get only the static check.

16 KB check: the AAB is not checked with `bundletool dump config` because bundletool is not preinstalled on GitHub runners and a download would be a new dependency. `tool/check_android_page_alignment.py` checks the ELF alignment of the libraries in AAB and APK instead, and the APK additionally with `zipalign -v -c -P 16 4`.
