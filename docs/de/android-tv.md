# Android TV

English version: [docs/en/android-tv.md](../en/android-tv.md).

Die Android-App läuft auch auf Android TV, Google TV und Fire TV, bedient nur mit der Fernbedienung.

## Was die App deklariert

- Leanback-Starter: `MainActivity` hat einen Intent-Filter mit `LEANBACK_LAUNCHER`, die App erscheint auf dem TV-Startbildschirm.
- TV-Banner: `android/app/src/main/res/drawable-xhdpi/tv_banner.png` (320 x 180 px, App-Icon und Schriftzug auf dem Markenhintergrund). `tool/generate_icons.sh` baut es neu.
- Optionale Funktionen: Touchscreen, Faketouch und Leanback sind `required="false"` (dazu Telefon, Mikrofon und Kamera), damit ein Build auf Handys und Fernsehern installiert.

## Fernbedienung

- Der Host meldet `isTelevision` über den vorhandenen Android-Kanal (UI-Modus Fernseher). Überall sonst verhält sich die App wie bisher.
- Auf dem Fernseher setzt die erste Pfeiltaste den Fokus auf das erste Bedienelement. Sonst schalten die Pfeile den Sender und die Lautstärke, solange kein Element den Fokus hat; auf dem Fernseher sind sie nur Navigation.
- Danach bewegt der Richtungsfokus von Flutter mit dem Steuerkreuz zwischen den Elementen. OK (DPAD_CENTER, select) löst das fokussierte Element aus. Zurück führt zu den Sendern.
- Sichtbarer Fokus: Alle Elemente zeichnen den Fokusring. Auf dem Fernseher ist der Ring 4 dp statt 2 dp stark und die Fokusfläche kräftiger (`LinefmFocusStyle`, `buildLinefmTheme(television: true)`), damit er vom Sofa aus lesbar ist. Auf dem Fernseher ist der Ring immer sichtbar (`FocusHighlightStrategy.alwaysTraditional`); im Automatikmodus blieb Flutter bei Fernbedienungstasten auf „Touch“, der Fokus wanderte unsichtbar. Gefüllte Knöpfe werden im Fokus zur Seitenfarbe mit Akzentring; Segmentgruppen und Auswahllisten bekommen den Ring um die ganze Gruppe. `test/app/tv_focus_ring_walk_test.dart` prüft jedes Fokusziel der Hauptseiten und der Weckerseite.
- Der Player-Bereich ist auf dem Fernseher selbst kein Fokusziel. Sonst landete der Fokus vom Zahnrad aus mit Rechts oder Oben auf der unsichtbaren Fläche der ganzen Player-Spalte, und Links und Rechts schalteten dort nur den Sender. Die Pfeile wechseln im Player auf dem Fernseher nie den Sender, sie bewegen nur den Fokus.

## Tests

`test/app/tv_focus_test.dart` sendet Steuerkreuz-Tasten auf der Android-Zielplattform mit dem TV-Flag: Der Fokus wandert, statt den Sender zu wechseln, jeder Hauptbildschirm (Sender, Player, Verlauf, Favoriten, Einstellungen) ist mit mehreren Elementen erreichbar, der Ring hat die TV-Stärke, vom Zahnrad aus landet jeder Schritt auf einem einzelnen Bedienelement, und die Zeile „Wecker“ samt Weckerseite ist erreichbar. Kein Emulator nötig.

## Emulator-Prüfung

Nicht Teil der CI. TV-AVD anlegen (`system-images;android-36;android-tv;x86_64`), Debug-APK installieren, mit `adb shell input keyevent KEYCODE_DPAD_DOWN` und `KEYCODE_DPAD_CENTER` navigieren, Screenshots mit `adb exec-out screencap -p`. Ergebnisse kommen in die Geräte-Testliste.
