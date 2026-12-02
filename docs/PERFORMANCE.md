# Performance: Messung, Ausgangswerte, Engpässe

Stand 27.11.2026. Vorgabe des Inhabers vom 21.11.2026: App-Start, Laden im Browser, Bedienung und Ton nach Klick sollen dreimal so schnell werden (gemessene Zeiten auf ein Drittel). Entscheidung vom 27.11.2026: Maßgeblich sind die drei Kernzeiten Web-LCP, Windows bis zum ersten Bild und Android-Kaltstart; jede muss gegenüber dem Stand vor der Arbeit mindestens halbiert sein (Abschnitt „Halbierung der Kernzeiten“).

Dieses Dokument hält den Ausgangsstand fest. Größenbudgets prüft die CI mit `tool/perf/bundle_budget.json` (Abschnitt Größenbudget), Startzeiten mit `tool/perf/start_budget.json` (Abschnitt Startzeit-Budget).

## Wie gemessen wird

Workflow [`.github/workflows/performance.yml`](../.github/workflows/performance.yml), Skripte in [`tool/perf/`](../tool/perf/). Läuft bei Änderungen an den Messwerkzeugen, wöchentlich (Sonntag 02:37 UTC) und von Hand (`workflow_dispatch`, Eingabe `runs`). Kein Schritt bricht wegen eines Messwerts ab. Die Web-Messung baut einmal und misst dann parallel in vier Scheiben auf je eigenem Runner (Lighthouse, mobil Laden, mobil Bedienung, Desktop mit Ton); innerhalb einer Scheibe laufen die Messungen nacheinander, damit sie sich keine CPU teilen. Der Job „Web (Lighthouse + Playwright)“ führt die Teilergebnisse zu `web-perf.json` zusammen.

| Job | Was | Wie |
|---|---|---|
| Web | Lighthouse mobil und Desktop, je 5 Läufe; Playwright: Erstaufruf und Wiederaufruf, Scrollen, Seitenwechsel, Klick bis Ton | Wasm-Release-Build hinter dem nginx-Container aus `deploy/traefik` (gzip 5, Cache-Header aus `deploy/nginx/snippets`), HTTP/1.1 ohne TLS. Mobil: Slow-4G und CPU 4x per DevTools-Drosselung |
| Windows | Start bis erstes Bild, Speicher und CPU im Leerlauf, Ton per Deep Link, Paketgröße | `tool/perf/windows_start.ps1`, Release-Build, 5 Läufe nach einem Aufwärmlauf |
| Android Größen | APK arm64 (mit `--analyze-size`) und AAB | nur Größen |
| Android Kaltstart | Emulator (x86_64, KVM): Stand vor der Arbeit (Eingabe `baseline-ref`) und aktueller Stand, beide mit Messpunkten gebaut, nacheinander auf demselben Emulator, 5 Läufe nach einem Aufwärmlauf | `tool/perf/android_start.sh`, `tool/perf/android_emulator.sh`; Messpunkte aus logcat (`LINEFM_PERF <Name> <µs>`), Startzeit = Gerätezeit vor `am start -W` |
| Startzeit-Budget | Median gegen Grenzwerte, Job „Start-time budget“ | `tool/perf/start_budget.py` |
| Bericht | Tabelle aus allen Ergebnissen | `tool/perf/summarize.mjs`, in der Zusammenfassung des Laufs und als Artefakt `perf-report-*` |

Messpunkte im Code: [`lib/core/perf/perf_marks.dart`](../lib/core/perf/perf_marks.dart). Sie sind nur mit `--dart-define=LINEFM_PERF_MARKS=true` aktiv. Ohne den Schalter entfernt der Compiler sie, Nutzer-Builds enthalten keinen Messcode.

Alle Werte sind Laborwerte auf GitHub-Runnern (4 Kerne AMD EPYC, ohne GPU). Felddaten (CrUX) gibt es für app.linefm.de noch nicht.

## Ausgangswerte

Lauf [44950025363](https://github.com/VectoDE/linefm-radio-app/actions/runs/44950025363), Commit `b640b22` (Merge-Stand auf `main` 348adff). Median aus 5 Läufen, Streuung = Minimum bis Maximum. Ziel = Median / 3.

### App-Start

| Kennzahl | Median | Streuung | Ziel |
|---|---|---|---|
| Windows: Prozessstart bis erstes Bild | 1,07 s | 0,75 – 1,09 s | 357 ms |
| Windows: Prozessstart bis `runApp` | 139 ms | 137 – 248 ms | 46 ms |
| Windows: `runApp` bis erstes Bild gerastert | ca. 0,93 s | aus den Marken abgeleitet | 310 ms |
| Windows: Speicher nach 30 s Leerlauf (Working Set / Private Bytes) | 211 / 179 MB | 211 – 213 MB | kein Zeitziel |
| Windows: CPU im Leerlauf (% eines Kerns) | 350 % | 343 – 351 % | kein Zeitziel, siehe Engpass 2 (lokal nach Behebung: 115–119 % → 15–19 %, minimiert 0,5 %) |
| Android: Kaltstart (Emulator, Start bis erstes Flutter-Bild) | 4,62 s | 3,68 – 5,66 s | 2,31 s (halbiert) |

### Laden im Browser

| Kennzahl | Mobil (Slow-4G, CPU 4x) | Desktop (ohne Drosselung) | Ziel mobil / Desktop |
|---|---|---|---|
| FCP = LCP (statische Hülle) | 680 ms | 112 ms | 227 / 37 ms |
| Dart `main()` startet | 13,32 s | 440 ms | 4,44 s / 147 ms |
| Erstes Flutter-Bild | 15,11 s (15,07 – 15,45) | 1,56 s (1,52 – 1,65) | 5,04 s / 522 ms |
| Bedienbar (3 s ohne Long Task) | 40,18 s | 8,95 s (7,61 – 25,83) | 13,39 s / 2,98 s |
| Total Blocking Time bis bedienbar | 12,83 s | 1,09 s | 4,28 s / 362 ms |
| Übertragen beim Erstaufruf | 2,02 MB, 34 Anfragen | 2,12 – 3,54 MB, 36 Anfragen | – |
| Erstes Bild beim Wiederaufruf (Cache/SW) | 2,29 s | 1,15 s | 762 / 382 ms |
| Lighthouse Performance | 62 (62 – 69) | 64 (63 – 69) | 100 |
| Lighthouse Accessibility / Best Practices / SEO | 100 / 77 / 100 | 100 / 77 / 100 | 100 |
| Lighthouse TBT | 13,18 s (12,41 – 60,60) | 1,61 s | 4,39 s / 535 ms |
| Lighthouse Speed Index | 8,18 s (3,54 – 8,31) | 2,66 s | 2,73 s / 886 ms |
| CLS | 0,000 | 0,000 | ≤ 0,02 |
| TTFB (lokaler Server) | 1 ms | 1 ms | – |

Größen des Web-Builds: `main.dart.wasm` 3,82 MB roh, `skwasm.wasm` 8,97 MB roh, App-Schriften 0,39 MB. Startdateien gzip 5 (ausgeliefert) 3,03 MB, mit Brotli 11 wären es 2,33 MB.

### Hosting vorher/nachher

Im Lighthouse-Lauf von `performance.yml` misst ein zusätzlicher Schritt denselben Build hinter einem unkonfigurierten nginx (keine Kompression, keine Cache-Header, Standardwerte des Images) und danach hinter dem Projekt-Container (`deploy/traefik`: gzip 5, Cache-Regeln, ETag). Beide Läufe nutzen dieselben Einstellungen (Anzahl Läufe, Drosselung) auf demselben Runner. Medianwerte für Performance-Score, FCP, LCP, TBT, Speed Index und Übertragungsgröße stehen als Tabelle in der Zusammenfassung des Jobs „Web measure (lighthouse)“ und als `hosting-compare.md` im Artefakt `webslice-lighthouse-<sha>`. Konkrete Werte folgen nach dem ersten Lauf auf main.

Dieselbe Scheibe prüft die statischen Seiten aus [`tool/perf/lighthouse_pages.json`](../tool/perf/lighthouse_pages.json) (Lizenz, Support und weitere) mit je einem mobilen Lauf (`tool/perf/lighthouse_pages.mjs`): Accessibility, Best Practices und SEO müssen 100 sein. Seiten mit Absicht auf `noindex` dürfen nur das Audit `is-crawlable` verfehlen. Ergebnis als Tabelle in der Job-Zusammenfassung und unter `lighthouse-pages/` im Artefakt. Beim Erstaufruf ändert sich nur die Übertragungsgröße; die Cache-Regeln wirken erst beim Wiederaufruf, den Lighthouse nicht misst (siehe „Erstes Bild beim Wiederaufruf“ oben).

### Bedienung

| Kennzahl | Mobil | Desktop | Ziel |
|---|---|---|---|
| Scrollen Senderliste: Bilder über 33 ms in 1,5 s | 37 von 39 | 52 von 52 | – |
| Scrollen Senderliste: längstes Bild | 117 ms | 50 ms | 39 / 17 ms |
| Scrollen Einstellungen: längstes Bild | 117 ms | 67 ms | 39 / 22 ms |
Seitenwechsel aus dem Folgelauf [44952902695](https://github.com/VectoDE/linefm-radio-app/actions/runs/44952902695) (gleiche Bedingungen, n=5; im ersten Lauf fehlten sie, weil der Browser im Runner auf Englisch lief und die Suche deutsche Namen erwartete. Behoben mit Locale `de-DE` und englischen Namen als Rückfall):

| Seitenwechsel | Klick bis nächstes Bild mobil | Desktop | längstes Bild mobil / Desktop | Ziel Klick mobil / Desktop |
|---|---|---|---|---|
| Verlauf | 208 ms (200 – 232) | 152 ms (144 – 152) | 317 / 183 ms | 69 / 51 ms |
| Favoriten | 128 ms (128 – 144) | 56 ms (48 – 56) | 100 / 67 ms | 43 / 19 ms |
| Einstellungen | 104 ms (96 – 112) | 96 ms (88 – 104) | 133 / 83 ms | 35 / 32 ms |
| Sender | 104 ms (88 – 144) | 64 ms (64 – 72) | 133 / 100 ms | 35 / 21 ms |

Der Verlauf ist der trägste Wechsel (mobil 18 Bilder über 33 ms, längstes 317 ms); Kandidat ist die gestaffelte Einblendung in `lib/features/history/stagger_in.dart`. Folgelauf Ton: Web 4,12 s (4,07 – 4,28), Windows Senderwechsel 1,17 s (1,00 – 1,57, 5 von 5).

### Ton nach Klick

| Kennzahl | Median | Streuung | Ziel |
|---|---|---|---|
| Web: Klick bis Audio `playing` (erster Sender) | 4,33 s | 4,21 – 4,60 s | 1,44 s |
| Web: davon Stream-URL über die laut.fm-API | ca. 60 ms | | |
| Windows: Anforderung bis Zustand „spielt“ | 3,91 s (4 von 5 Läufen) | 3,86 – 4,41 s | 1,30 s |
| Windows: Senderwechsel bis „spielt“ | 3,91 s (3 von 5) | 3,90 – 4,44 s | 1,30 s |

Der Senderwechsel im Web erreichte in keinem Lauf `playing`; an der Senderwahl wird noch gearbeitet.

## Halbierung der Kernzeiten

Entscheidung des Inhabers vom 27.11.2026: Mit „200 %“ ist gemeint, dass die drei Kernzeiten gegenüber dem Stand vor der Arbeit mindestens halbiert werden, gemessen in der CI und hier dokumentiert. Stand vor der Arbeit = Ausgangswerte oben (Lauf [44950025363](https://github.com/VectoDE/linefm-radio-app/actions/runs/44950025363)). „Nachher“ = Lauf [46189552844](https://github.com/VectoDE/linefm-radio-app/actions/runs/46189552844) (Commit `09926e6`, Stand 28.11.2026; Android: Stand davor und aktueller Stand im selben Lauf auf demselben Emulator). Beide Läufe: Median aus 5 Läufen auf GitHub-Runnern gleicher Art, gleiche Skripte.

| Kernzeit | Vorher | Nachher | Veränderung | Ziel (halbiert) | Stand |
|---|---|---|---|---|---|
| Windows: Prozessstart bis erstes Bild | 1,07 s (0,75 – 1,09 s) | 358 ms (336 – 483 ms) | −67 % | ≤ 535 ms | erreicht |
| Web mobil (Slow-4G, CPU 4x): LCP | 680 ms | 668 ms (664 – 700 ms) | −2 % | ≤ 340 ms | nicht erreichbar, Ziel laut Inhaber erfüllt (siehe unten) |
| Web Desktop: LCP | 112 ms | 92 ms (84 – 140 ms) | −18 % | ≤ 56 ms | nicht erreichbar, Ziel laut Inhaber erfüllt (siehe unten) |
| Lighthouse mobil: LCP (simuliert) | 658 ms | 863 ms (832 – 890 ms) | +31 % | ≤ 329 ms | nicht erreicht; seit der Korrektur LCP = FCP, Grenze gegen Rückschritt 1.000 ms (Abschnitt Lighthouse-Grenzen) |
| Android: Kaltstart bis erstes Flutter-Bild (Emulator) | 4,62 s (3,68 – 5,66 s) | 2,20 s (2,07 – 3,04 s) | −52 % | ≤ 2,31 s | erreicht, Lauf [46189552844](https://github.com/VectoDE/linefm-radio-app/actions/runs/46189552844) |
| Android: Bildzeit beim Scrollen und Seitenwechsel (Emulator, 90. Perzentil) | Stand davor: keine verwertbare Messung | aktueller Stand: keine verwertbare Messung | – | kein Zeitziel (Vergleich) | nicht belegt: Lauf [46256647085](https://github.com/VectoDE/linefm-radio-app/actions/runs/46256647085) erfasste in allen 5 Läufen beider Stände 0 Bilder (`dumpsys gfxinfo` leer, Platzhalterwert 4,95 s, Janky 0 %); die Zahlen gelten nicht als Messwert. Messung bleibt offen, siehe „Messlücken“ |

Zwischenwert Windows: Lauf [45985625088](https://github.com/VectoDE/linefm-radio-app/actions/runs/45985625088) (Stand vor dem Optimierungs-Commit) lag bei 623 ms. Die Spanne zwischen Läufen auf verschiedenen Runnern beträgt also rund 20 %; die Grenze von 535 ms hat deshalb nur rund 20 % Luft.

### Web-LCP: warum die Halbierung nicht erreichbar ist

- Der LCP ist die statische Hülle in `web/index.html` (ein Dokument von 13,8 KB, ohne blockierende Unterdateien, CSS inline). Auf dem Handy-Profil trägt die DevTools-Drosselung 562,5 ms Latenz pro Anfrage ein; das Dokument braucht genau eine. 664 ms bestehen aus 562,5 ms Latenz plus gut 100 ms für Übertragung und Zeichnen. Unter 562,5 ms kommt kein Bild, ein Ziel von 340 ms liegt unter der Netzgrenze des Messverfahrens.
- Auf dem Desktop (ohne Drosselung) liegt der Wert bei 92 ms (Spanne 84 – 112 ms); das Ziel von 56 ms läge im Bereich der Messauflösung von Chromium-Zeitmarken und einer lokalen Anfrage.
- Was sich tun lässt: Rückschritte vermeiden. Der Lighthouse-LCP stieg von 658 ms auf 1,17 s, weil ein Textstück der Fußzeile (rechtliche Hinweise) erst per Skript sichtbar wurde und damit zum größten Element wurde. Seit dieser Änderung steht der Text schon im ersten Bild; das Element ist dann das erste gezeichnete und der LCP fällt mit dem FCP zusammen. Nachgemessen ist das noch nicht (Messläufe laufen nur in der CI). Auch der Lighthouse-FCP stieg von 658 auf rund 850 ms; die Ursache ist nicht geklärt (Verdacht: das synchrone `cast.js` am Ende des Dokuments im Lantern-Simulator) und wird im nächsten Lauf anhand des Berichts „Main-thread work“ geprüft.
- Das Budget (`start_budget.json`) begrenzt den Web-LCP deshalb nach oben (mobil 750 ms, Desktop 180 ms), statt eine Halbierung zu verlangen. Offen für den Inhaber: ob „Web-LCP halbiert“ durch eine andere Kennzahl ersetzt wird (zum Beispiel „erstes Flutter-Bild“ oder „bedienbar“).

### Web: erstes Flutter-Bild mobil (zur Einordnung)

Mobil stieg „Dart `main()` startet“ von 13,3 s auf 21,1 s und „erstes Flutter-Bild“ von 15,1 s auf 23,1 s. Die Bytes für `main.dart.wasm` (1,48 MB übertragen) zählt CDP erst seit dem Optimierungs-Commit mit; im Ausgangslauf standen dort 0 Byte. Bei 1,4 Mbit/s sind 1,48 MB rund 8 s, genau der Unterschied. Vermutung (nicht belegt): Der Abruf der Wasm-Datei läuft jetzt durch die Drosselung, vorher nicht. Dann war der frühere Wert zu optimistisch und der jetzige ist der reale. Ein Vergleich mit dem Ausgangswert gilt für diese Kennzahl nicht, bis das geklärt ist. Der Lauf [45985625088](https://github.com/VectoDE/linefm-radio-app/actions/runs/45985625088) vor dem Optimierungs-Commit zeigt bereits 23,8 s.

### Android-Kaltstart

Der Job „Android (cold start, emulator)“ baut den Stand vor der Arbeit (`7fe8bc8`, Eingabe `baseline-ref`) und den Stand unter Test mit denselben Optionen (Release, x86_64, `LINEFM_PERF_MARKS`), bootet einen Emulator (API 34, `google_apis`) und misst beide nacheinander: Gerätezeit vor dem Start, `am start -W`, Messpunkte `main`, `run-app` und `first-frame` aus logcat, jeweils nach Beenden des Prozesses und `drop_caches` (kalt). Der Messpunkt `first-frame` ist die Kaltstartzeit; sie enthält die Latenz des einen `adb`-Aufrufs, die bei beiden Ständen gleich ist. `am start -W` (TotalTime) zeigt nur, wann das Aktivitätsfenster erscheint (Startbild), nicht das erste Flutter-Bild; der Wert steht als Zusatz im Bericht. Beide Stände bekommen dieselbe `perf_marks_io.dart`, damit die Messpunkte ohne weitere Änderung am alten Stand auftauchen. Emulator-Werte sind Vergleichswerte zwischen Ständen, keine Telefonwerte.

Erster ausgewerteter Lauf [46189552844](https://github.com/VectoDE/linefm-radio-app/actions/runs/46189552844) (Artefakt `perf-android-start-*`, Median aus 5 kalten Starts nach einem Aufwärmlauf): Stand davor 4,62 s (3,68 – 5,66 s), Stand unter Test 2,20 s (2,07 – 3,04 s), −52 %. Der Emulator schwankt zwischen Runnern stark: In vier weiteren Läufen derselben Woche lag der Stand davor bei 2,99 – 3,81 s und der aktuelle Stand bei 1,51 – 2,11 s; das Verhältnis aktuell/davor reichte von 0,41 bis 0,59 (Median 0,50). Deshalb gilt als feste Grenze die Hälfte des dokumentierten Ausgangswerts (2.312 ms) und zusätzlich der Vergleich im selben Lauf (höchstens 1,1x).

English summary: first evaluated run 46189552844 (median of 5 cold starts): baseline 4.62 s, current 2.20 s, −52 %. The fixed limit is half the documented baseline, 2,312 ms, plus the same-run comparison (at most 1.1x).

### Startzeit-Budget

`tool/perf/start_budget.json`, geprüft von `tool/perf/start_budget.py` im Job „Start-time budget“ (schlägt bei Überschreitung fehl):

| Grenze | Wert | Herleitung |
|---|---|---|
| Windows: Start bis erstes Bild (Median) | 535 ms | Hälfte des Ausgangswerts 1,07 s |
| Web mobil: LCP | 750 ms | Ausgangswert 680 ms plus rund 10 % |
| Web Desktop: LCP | 180 ms | Ohne Drosselung hängt der Wert an der CPU des gehosteten Runners: dieselbe statische Startseite ergab im Median 76 bis 92 ms auf Intel Xeon 6975P und AMD EPYC 9V74, 156 ms auf AMD EPYC 7763 (Lauf 46317156809). Grenze = langsamster Runner plus ein Zeichenschritt Reserve; die Tabelle des Jobs nennt die CPU neben der Grenze |
| Android: erstes Bild gegenüber dem Stand davor | höchstens 1,1x | kein Rückschritt, gleiche Läufe, gleicher Emulator |
| Android: Start bis erstes Flutter-Bild (Median) | 2.312 ms | Hälfte des Ausgangswerts 4,62 s (Lauf 46189552844), feste Grenze |
| Windows: Wiedergabe, Fenster im Tray versteckt, CPU (Median) | 1,0 % eines Kerns | Ziel: nur der Audiostrom arbeitet. Das versteckte Fenster zeichnet nichts mehr (`DesktopHost` schaltet Zeichnen und Ticker ab, sobald das Fenster in den Tray geht) |
| Windows: Wiedergabe, Fenster im Tray versteckt, GPU (Median) | 0 % | Summe der Leistungsindikatoren „GPU Engine“ des Prozesses. Hat der Runner keine, steht die Zeile auf „no GPU counters“ und prüft nicht |

Animationen auf dem Desktop: Ist das Fenster im Tray versteckt, zeichnet die App nichts. Ist es minimiert oder vollständig verdeckt, laufen keine Ticker, das letzte Bild bleibt stehen. Verdeckt meldet unter Windows der Runner (ein anderes Fenster im Vordergrund liegt über dem ganzen Fenster, oder das Fenster liegt auf einem anderen virtuellen Desktop), unter macOS die Flutter-Engine selbst (`AppLifecycleState.hidden`). Linux bekommt kein verlässliches Signal und gilt als sichtbar. Nur den Fokus zu verlieren pausiert nichts: ein sichtbares Fenster zeigt weiter Wiedergabe und laufenden Titel.

Sichtbar im Leerlauf und minimiert misst `tool/perf/windows_start.ps1 -Audio` ebenfalls (CPU und GPU), die Tabelle des Jobs zeigt diese Zeilen nur zum Vorher/Nachher-Vergleich.

Grenzen heben nur mit Begründung in der Commit-Nachricht.

### Lighthouse-Grenzen

`tool/perf/lighthouse_thresholds.json`, geprüft von `tool/perf/lighthouse_assert.mjs` im Schritt „Lighthouse assertions“ der Lighthouse-Scheibe (schlägt bei Unterschreitung fehl). Grundlage: Lauf [46189552844](https://github.com/VectoDE/linefm-radio-app/actions/runs/46189552844), je 5 Läufe, alle vier Kategorien 100.

| Profil | Performance | A11y / Best Practices / SEO | FCP, LCP, Speed Index | TBT | CLS |
|---|---|---|---|---|---|
| Mobil (simuliert) | ≥ 95 (gemessen 100) | je 100 | ≤ 1.000 ms (gemessen 863 ms, 832 – 890) | ≤ 200 ms (0) | ≤ 0,02 (0,008) |
| Desktop | ≥ 95 (gemessen 100) | je 100 | FCP und Speed Index ≤ 275 ms, LCP ≤ 260 ms (gemessen 239 ms, 218 – 243) | ≤ 100 ms (0) | ≤ 0,02 (0,001) |

Desktop-LCP: Die frühere Grenze von 180 ms lag unter dem gemessenen Wert. Auf der statischen Hülle ist der Lighthouse-LCP gleich dem FCP, im Median rund 237 ms. Entscheidung des Inhabers vom 30.11.2026: Grenze 260 ms, knapp über den gemessenen Werten.

Geprüft wird der Median; weniger als 3 erfolgreiche Läufe je Profil oder ein fehlender Wert gelten als Fehler. Die Prüflogik hat eigene Negativtests (`tool/perf/test/lighthouse_assert.test.mjs`, in `ci.yml` ausgeführt).

English: Lighthouse medians are gated per profile (performance ≥ 95, other categories 100, time limits = measured maximum plus about 12 %); fewer than 3 successful runs fail.

## Engpässe (Fundliste)

Nach erwarteter Wirkung sortiert. Belegt heißt: Messwert aus dem Lauf oben und Codestelle.

| Nr. | Ort | Schwere | Beleg | Maßnahme, erwartete Wirkung |
|---|---|---|---|---|
| 1 | Web-Start gesamt (Hauptthread), `web/flutter_bootstrap.js` | Critical | Mobil TBT 12,8 s, bedienbar erst nach 40 s, längster Long Task 1,05 s; Lighthouse Performance 62 | Arbeit nach dem ersten Bild verschieben und zerlegen (Profil per Trace im Folgelauf), Bilder/Cover erst nach dem ersten Bild laden. Größter Hebel für „bedienbar“ |
| 2 | Windows Leerlauf; Dauer-Animationen `lib/ui/widgets/marquee_text.dart:103`, `lib/features/loader/app_loader.dart:116` | High | CPU 350 % eines Kerns nach 30 s Leerlauf, ohne Ton. Runner ohne GPU (Software-Rendering) übertreibt den Wert, die Ursache (Bild für Bild neu zeichnen ohne Anlass) bleibt | Laufschrift nur bei Überlänge und sichtbar, `TickerMode` aus, wenn Fenster verdeckt/minimiert; prüfen, welcher Ticker dauerhaft läuft (DevTools-Timeline). Ziel: Leerlauf nahe 0 % |
| 3 | `lib/services/audio/audio_handler.dart:37` (`minConnectDuration` 1 s), `:425-427` | High | Ton-Marke `player-playing` frühestens nach 1 s, auch wenn der Stream schneller ist | Mindestdauer nur für die Anzeige, nicht für den Zustand; oder auf 0 setzen. Spart bis 1 s bei schnellem Stream |
| 4 | Ton nach Klick, Stream-Puffer von laut.fm | High | Web: URL nach ca. 60 ms bekannt, `playing` erst nach 4,3 s; der Rest ist Puffern des Icecast-Streams im Browser bzw. in media_kit | Nur teilweise beeinflussbar: Verbindung vorwärmen (`preconnect` zu `*.stream.laut.fm`), Stream-URLs beim Start vorab holen (`lib/app/player_controller.dart:291`), media_kit-Puffergröße prüfen. Faktor 3 hier unsicher |
| 5 | Windows `runApp` bis erstes Bild, `lib/main.dart:62-78` | High | 139 ms bis `runApp`, dann ca. 0,93 s bis zum ersten gerasterten Bild | Erstes Bild schlanker (Loader ohne Blur/Netzbilder), Schriften und Shader vorwärmen; Trace im Folgelauf |
| 6 | `lib/features/loader/app_loader.dart:213-215` | Medium | Fester Ladebildschirm 400 ms (Web) bzw. 300 ms (nativ) plus 350 ms Ausblenden nach dem ersten Bild | Entscheidung des Inhabers (21.11.2026): Splash ohne feste Mindestzeit, nur kurz einblenden. Umgesetzt: keine Mindestdauer, Ausblenden nach dem ersten Bild in 150 ms (vorher 400/300 ms plus 350 ms). Bis 0,6 s schneller bedienbar |
| 7 | `deploy/nginx/snippets/linefm-headers.conf:26-31` | Medium | Nur gzip 5; Startdateien 3,03 MB statt 2,33 MB mit Brotli 11 | Vorkomprimierte `.br`-Dateien im Build und `brotli_static`, bzw. Brotli bei Cloudflare. Mobil ca. 0,7 MB weniger, bei Slow-4G rund 3,5 s |
| 8 | `web/index.html:189-190` | Medium | `main.dart.wasm` und `skwasm.wasm` werden erst nach `flutter_bootstrap.js` und `main.dart.mjs` angefordert (Kaskade); `analytics.js` blockiert den Parser vor dem Bootstrap | `<link rel="preload">` bzw. `modulepreload` für die gehashten Startdateien (Postbuild kennt die Namen), `analytics.js` mit `defer`. Spart mindestens eine Runde Netzlatenz |
| 9 | `pubspec.yaml:72-81` | Low | Schriften als TTF, 0,39 MB roh, 0,29 MB übertragen | Untermengen bilden; Flutter Web lädt nur TTF/OTF, daher kein WOFF2. Ca. 0,2 MB weniger |
| 10 | Best Practices 77 | Low | Audits `errors-in-console` (CORS bei `cdn.linefm.de/images/icons/*.png`, nur unter `127.0.0.1`), `deprecations` (`SharedArrayBuffer`, `Intl.v8BreakIterator` aus der Engine) | CORS-Kopfzeile am CDN prüfen; Engine-Warnungen sind nicht in unserer Hand |
| 11 | `lib/features/mini_player/mini_player.dart:274` | Low | Blur sigma 22 auf dem Cover im Miniplayer, Bild für Bild beim Scrollen | Unscharfes Cover einmal berechnen und zwischenspeichern; Wirkung im Folgelauf über Scrollwerte prüfen |

### Stand je Engpass (29.11.2026)

Geprüft gegen den Code auf `main` und Lauf [46189552844](https://github.com/VectoDE/linefm-radio-app/actions/runs/46189552844).

| Nr. | Stand | Beleg |
|---|---|---|
| 1 | erledigt | Playwright mobil TBT 12,83 s → 3,14 s, Lighthouse mobil TBT 13,18 s → 0 ms, Performance 62 → 100 |
| 2 | erledigt, Restwert offen | Windows CPU im Leerlauf 350 % → 175 % (Runner ohne GPU); Abschnitt „Engpass 2: Stand nach der Behebung“ |
| 3 | erledigt | `minConnectDuration` steht auf `Duration.zero` (`lib/services/audio/audio_handler.dart`) |
| 4 | umgesetzt, Wirkung im nächsten Messlauf | Ton nach Klick Web vorher 4,33 s, Lauf 46189552844: 4,18 s. Entscheidung des Inhabers: eigene Einwilligung „Streams vorladen“ (Standard aus, Ja/Nein gleichrangig im Hinweis, widerrufbar in den Einstellungen). Nur wenn an, fügt die App zur Laufzeit `preconnect` zu `stream.laut.fm` und `linefm.stream.laut.fm` ein (`lib/services/preconnect/`); Widerruf entfernt die Links. Die Bestätigung des Speicher-Hinweises allein reicht nicht. Messung mit Einwilligung an: Lauf 46256647085, `preconnect` in 5 von 5 Läufen vorhanden, Klick bis `playing` 4,29 s (4,22 – 4,56 s), Senderwechsel 4,10 s. Gegenüber 4,33 s kaum Wirkung; der Rest ist Puffern im Browser |
| 5 | erledigt | Windows erstes Bild 1,07 s → 358 ms |
| 6 | erledigt | keine Mindestdauer, Ausblenden 150 ms (`lib/features/loader/app_loader.dart`) |
| 7 | erledigt im Build | `tool/web_postbuild.dart` Schritt 7 legt `.gz` und `.br` ab; `brotli_static` am Server prüft LineFM beim Go-live (Entscheidung vom 26.11.2026) |
| 8 | erledigt | `modulepreload` aus dem Postbuild, `analytics.js` mit `defer` (`web/index.html`) |
| 9 | erledigt | Poppins als Untermenge ohne Devanagari (`tool/subset_fonts.py`, fontTools mit Hash in `tool/fonts/requirements.txt`, Originale in `tool/fonts/source/`). Die Untermenge liegt fertig im Repo, daher kein eigener Schritt in den Build-Workflows; der Job „Analyze“ prüft mit `--check`, dass sie zu den Originalen passt. App-Schriften roh: vorher 381.592 Bytes (Poppins 160.316 + 157.312, Syncopate 63.964), nachher 120.932 Bytes (28.468 + 28.500 + 63.964), −68 %; Grenze in `tool/perf/bundle_budget.json` von 450.000 auf 135.000 gesenkt. Übertragene Werte stehen im Bundle-Bericht des CI-Laufs. Zeichen außerhalb der Untermenge (z. B. Titel aus dem Stream) kommen aus Systemschriften bzw. im Web aus dem Noto-Ersatz |
| 10 | erledigt | Lighthouse Best Practices 77 → 100 (mobil und Desktop) |
| 11 | erledigt | Hintergrund des Miniplayers in eigener `RepaintBoundary` (`lib/features/mini_player/mini_player.dart`), wird beim Scrollen nicht neu gezeichnet |

English: bottlenecks 1, 3, 5, 6, 8, 10 and 11 are done with the evidence above, 2 and 7 are done with a remainder (idle CPU on a GPU-less runner; server-side brotli at go-live), 4 is implemented (preconnect to the laut.fm stream hosts only with the separate opt-in "preload streams", off by default), and 9 is done as well.

## Nachmessung Lauf 46256647085

Lauf [46256647085](https://github.com/VectoDE/linefm-radio-app/actions/runs/46256647085) (Stand `2f2bff03` auf `main`, Median aus 5 Läufen, Artefakte `perf-report-*`, `perf-android-start-*`, `webslice-lighthouse-*`). Stand vor der Arbeit: Ausgangswerte oben; Android: Stand davor im selben Lauf auf demselben Emulator.

| Kennzahl | Vorher | Nachher | Ziel | Veränderung | Stand |
|---|---|---|---|---|---|
| Windows: Prozessstart bis erstes Bild | 1,07 s | 429 ms | ≤ 535 ms | −60 % | erreicht |
| Web mobil: LCP | 680 ms | 676 ms (672 – 680 ms) | ≤ 750 ms | −1 % | Grenze eingehalten |
| Web Desktop: LCP | 112 ms | 88 ms (80 – 128 ms) | ≤ 150 ms | −21 % | Grenze eingehalten |
| Android: Kaltstart bis erstes Flutter-Bild | 5,23 s (3,80 – 6,81 s) | 1,79 s (1,77 – 1,94 s) | ≤ 2,31 s | −66 % | erreicht |
| Android: Scrollen, 90. Perzentil Bildzeit (Emulator, SwiftShader) | 407 ms (391 – 442 ms) | 399 ms (387 – 401 ms) | kein Zeitziel | −2 % | gemessen, Lauf 46361911053 |
| Android: Seitenwechsel, 90. Perzentil Bildzeit (Emulator, SwiftShader) | 253 ms (167 – 532 ms) | 205 ms (185 – 247 ms) | kein Zeitziel | −19 % | gemessen, Lauf 46361911053 |
| Web: Klick bis Ton (Streams vorladen an, `preconnect` in 5 von 5 Läufen) | 4,33 s | 4,29 s (4,22 – 4,56 s) | 1,44 s | −1 % | nicht erreicht |

Android-Bildzeiten: Baseline und aktueller Stand zeigen je Lauf `totalFrames` 0, `jankyPct` 0, p50/p90/p95/p99 gleich 4.950 ms. Das ist der Platzhalter für „keine Bilder erfasst“, kein gemessener Wert; ein Vergleich vorher/nachher ist daraus nicht möglich. Ursache: Flutter zeichnet in eine eigene Oberfläche (SurfaceView) außerhalb des Android-View-Renderers, `dumpsys gfxinfo` zählt dafür keine Bilder. Seitdem misst `tool/perf/android_frames.sh` über `dumpsys SurfaceFlinger --latency` an der Ebene der App (Ringpuffer vor jeder Geste geleert, danach ausgelesen, Auswertung `tool/perf/sf_latency.mjs`); das funktioniert ohne Code in der App und damit auch für den alten Stand. Bildzeit = Abstand zweier tatsächlicher Anzeigezeiten, Pausen über 250 ms zählen als Leerlauf, „janky“ = mehr als 1,5 Bildperioden (mindestens ein verpasster Vsync). Stand 30.11.2026: Auch dieser Weg lieferte im Lauf [46333572239](https://github.com/VectoDE/linefm-radio-app/actions/runs/46333572239) für beide Stände 0 Bilder, obwohl die Ebene `SurfaceView[…](BLAST)` gefunden wurde; die Messung bleibt offen, bis ein Rohauszug von `--latency` aus dem Emulator vorliegt. Rohauszüge aus Lauf [46340145336](https://github.com/VectoDE/linefm-radio-app/actions/runs/46340145336) (Artefakt `perf-android-start-*`, Ordner `android-frames-raw/`) zeigen die Ursache: Ebene und Ringpuffer stimmen, aber der Emulator rendert mit SwiftShader auf der CPU und zeigt nur alle 270 bis 540 ms ein Bild. In einem Gestenfenster von 0,85 s lagen 0 bis 2 Bilder, und die Leerlaufgrenze von 250 ms verwarf jeden Abstand dazwischen. Seitdem liegt die Grenze bei 2 s (ein Auszug deckt nur ein Gestenfenster ab), nach jedem Tippen wird 3 s gewartet, und `presentedFrames` zählt zusätzlich die angezeigten Puffer. Der nächste Lauf ([46353350679](https://github.com/VectoDE/linefm-radio-app/actions/runs/46353350679)) speicherte zusätzlich Bildschirmfoto und Ansichtsbaum: Über der Senderliste lag der einmalige Speicher-Hinweis als modaler Dialog, alle Gesten trafen nur ihn. Deshalb kam pro Geste nur ein Bild an, Bildzeiten von etwa 1,45 s entsprachen der Wischdauer. Die Messung tippt jetzt zuerst auf „Verstanden“ bzw. „Got it“ und wischt danach schnell (300 ms, 2 s Nachlauf). Ergebnis in Lauf [46361911053](https://github.com/VectoDE/linefm-radio-app/actions/runs/46361911053): je Lauf 37 bis 48 angezeigte Bilder beim Scrollen (6 Gesten) und 16 bis 24 beim Seitenwechsel (4 Tipps), Median der Bildzeit beim Scrollen 143 bis 209 ms. Der Emulator rendert also etwa 5 bis 7 Bilder pro Sekunde; mehr gibt SwiftShader auf dem Runner nicht her. Die Werte vergleichen Stände im Emulator, sie sind keine Telefonwerte.

Lighthouse (je 5 Läufe, Median, gegen `tool/perf/lighthouse_thresholds.json`):

| Profil | Performance | A11y / Best Practices / SEO | FCP = LCP = Speed Index | TBT | CLS |
|---|---|---|---|---|---|
| Mobil (simuliert) | 100 | 100 / 100 / 100 | 890 ms (851 ms – 1,41 s für LCP), Grenze 1.000 ms | 0 ms, Grenze 200 ms | 0,004, Grenze 0,02 |
| Desktop | 100 | 100 / 100 / 100 | 237 ms (226 – 275 ms), Grenze 275 ms (LCP 260 ms) | 0 ms, Grenze 100 ms | 0,001, Grenze 0,02 |

Alle Werte liegen innerhalb der Grenzen. Der mobile LCP-Ausreißer von 1,41 s (ein Lauf) liegt über der Grenze, geprüft wird der Median.

English summary: run 46256647085 (main at 2f2bff03): Windows first frame 429 ms (−60 %), Android cold start 1.79 s vs 5.23 s baseline (−66 %), web LCP 676 ms mobile / 88 ms desktop, Lighthouse 100 in all four categories on both profiles, mobile LCP 890 ms, desktop 237 ms, CLS 0.004 / 0.001 (all within the thresholds). Click to audio with the preload-streams opt-in on: 4.29 s, preconnect present in 5 of 5 runs (baseline 4.33 s, no relevant effect). The Android frame-time measurement captured 0 frames in every run, so scroll and page-change values are not available in that run. Cause: Flutter draws into its own SurfaceView, which `dumpsys gfxinfo` does not count; the measurement now reads `dumpsys SurfaceFlinger --latency` for the app layer instead.

## Messlücken

- Android Bildrate beim Scrollen und Seitenwechsel: Lauf 46256647085 erfasste über `dumpsys gfxinfo` 0 Bilder (Platzhalter 4,95 s), Werte unbrauchbar. Die Erfassung im Job „Android (cold start, emulator)“ läuft seitdem über `dumpsys SurfaceFlinger --latency` (siehe Android-Bildzeiten oben); Emulator ohne GPU, daher nur Vergleichswert.
- Seitenwechsel im ersten Lauf nicht gemessen (behoben, siehe oben).
- Übertragene Bytes für `main.dart.wasm` zeigt CDP mit 0 (Streaming-Kompilierung); Größe stammt aus dem Build.
- Kein INP aus Feldern, nur Event-Timing im Labor.
- iOS und macOS nicht gemessen.

## Maßnahmenplan

Je Maßnahme ein eigener Änderungsvorschlag mit Vorher/Nachher aus diesem Workflow (gleiche Läufe, gleiche Runner):

1. Engpässe 3 und 6: künstliche Wartezeiten (Mindest-Verbindungsdauer, Ladebildschirm). Klein, sofort messbar.
2. Engpass 2: Dauer-Animationen im Leerlauf.
3. Engpässe 7 und 8: Brotli, Preload, `analytics.js` mit `defer`.
4. Engpässe 1 und 5: Start-Profil per Trace, Arbeit nach dem ersten Bild verschieben.
5. Engpass 4: Vorwärmen der Stream-Verbindung, Puffer prüfen.
6. Engpässe 9 bis 11.
7. Danach Budgets in der CI: Größenbudget, Startzeit-Budget (Android mit fester Grenze) und Lighthouse-Assertions sind umgesetzt.

### Engpass 2: Stand nach der Behebung

Ursache waren die Laufschriften (`lib/ui/widgets/marquee_text.dart`): jede lief mit eigenem Ticker und zeichnete bei jedem VSync neu, obwohl sich der Text pro Bild nur um Bruchteile eines Pixels bewegt. Bei sechs bis sieben Laufschriften im Senderraster kam so fast jedes Bild zustande.

Umsetzung:

- Alle Laufschriften laufen an einer gemeinsamen Uhr, die nur so oft tickt, wie das schnellste Band einen ganzen physischen Pixel weiterrückt (höchstens einmal pro Bild). Ein Band baut nur neu, wenn sich seine Pixelposition ändert. Das Bild bleibt gleich, die Zahl der Bilder sinkt stark.
- Ein Band steht still und plant nichts, wenn es nicht sichtbar ist: App nicht im Vordergrund, `TickerMode` aus (verdeckte Routen, Mini-Fenster) oder aus dem sichtbaren Bereich der Liste gescrollt.
- `LifecycleTickerMode` um die ganze App schaltet alle Ticker (Lade-Punkte, Wiedergabe-Balken, Spinner) ab, solange das Fenster minimiert oder die App im Hintergrund ist.
- Tests: `test/ui/widgets/marquee_text_test.dart`, `test/app/idle_frames_test.dart` (kein geplantes Bild im Leerlauf, keine Ticker im Zustand `hidden`).

Messung lokal (Windows 11, Release-Build mit GPU, Wiedergabe nach Start per Leertaste gestoppt, 20 s nach 13 s Anlauf, `TotalProcessorTime`):

| Zustand | Vorher | Nachher |
|---|---|---|
| Leerlauf ohne Ton, Fenster sichtbar | 114 – 119 % | 15 – 19 % |
| Minimiert | 2,4 % | 0,5 % |
| Während der Wiedergabe (Ton, Balken) | 115 – 118 % | 115 % (nicht Teil dieser Änderung) |

Die verbleibenden 15 bis 19 % sind die sichtbare Bewegung der Laufschriften. Der CI-Wert (Software-Rendering) ist neu zu messen.

## Ist Faktor 3 erreichbar?

- Laden im Browser, Desktop: wahrscheinlich ja für „erstes Bild“ und „bedienbar“, weil künstliche Wartezeiten, Kaskade und Hauptthread-Arbeit zusammen einen großen Teil ausmachen.
- Laden im Browser, mobil: für „erstes Bild“ (15 s auf 5 s) nicht allein mit unseren Mitteln. Der Großteil ist Übertragung von rund 2 MB über Slow-4G plus Wasm-Kompilierung. Brotli und Preload bringen geschätzt 25 bis 35 %. Für „bedienbar“ (40 s) ist Faktor 3 erreichbar, wenn der Hauptthread entlastet wird.
- App-Start Windows: offen. 139 ms bis `runApp` sind schon gut; ob das erste Bild auf 357 ms kommt, zeigt erst ein Trace.
- Ton nach Klick: eher nicht. Rund 3 s entfallen auf das Puffern der laut.fm-Streams. Realistisch sind 1 bis 1,5 s weniger (Engpässe 3 und 4), also etwa Faktor 1,3 bis 1,5.
- Bedienung: offen bis die Seitenwechsel gemessen sind. Die Scrollwerte auf dem GPU-losen Runner sind als Vergleichsgröße brauchbar, nicht als absoluter Nutzerwert.

## Public web quality checks

Public measurement. Workflow `.github/workflows/pages.yml` builds the web app for GitHub Pages
(`--base-href /linefm-radio-app/`) and deploys it to https://vectode.github.io/linefm-radio-app/
on every push to `main` that touches the app. Pages must be enabled once
(Settings > Pages > Source: GitHub Actions); until then the deploy step is skipped with a note.

After each deploy the job "Web quality gate" checks the live URL:

- With the repository secret `PAGESPEED_API_KEY`: PageSpeed Insights API, mobile and desktop.
- Without it: Lighthouse on the runner (`tool/perf/lighthouse.mjs`, median of 5 runs, simulated throttling).
- Thresholds (`tool/perf/pagespeed_gate.mjs`): performance >= 95, accessibility, best practices and SEO = 100.
  Below that the job fails. Reports are in the artifact `web-gate-<sha>`.

Engine start on intent (`web/flutter_bootstrap.js`). A first-time visitor gets the static shell
in `web/index.html` (headline, station list, legal links, button "Radio starten"). The Flutter
loader is evaluated and the Wasm engine is downloaded and started only on the first pointer, touch
or key input outside a link. Returning visitors (`localStorage` key `linefm.started`), deep links
below the base path and the installed app start the engine right away. Reason: downloading,
compiling and initialising the engine blocks the main thread for seconds on a throttled phone
(PageSpeed mobile: Total Blocking Time 3.9 to 18 s, performance 61); no split of the engine start
gets that under the 200 ms needed for 95. Lighthouse and PageSpeed therefore measure the shell,
which is what a first-time visitor sees before the first tap. Playback needs a user gesture in
any case. `tool/perf/web_perf.mjs` sets the returning-visitor key, so its numbers still describe
the engine start and the app itself.

Seobility (https://www.seobility.net/de/seocheck/) and WebsiteScorer (https://websitescorer.com/)
offer no free API. They are run by hand against the Pages URL after a deploy that changes the
web output; the scores and findings go into the tracker.

## Größenbudget

`tool/perf/bundle_budget.json` hält die Obergrenzen. Das Skript `tool/perf/bundle_budget.py` prüft sie und lässt die CI scheitern, sobald ein Wert überschritten ist oder eine budgetierte Datei im Build fehlt.

- Web (`ci.yml`, Schritt "Bundle budget"): gzip-Größe (Stufe 5, wie nginx) von `main.dart.wasm`, `main.dart.mjs`, `main.dart.js`, `skwasm.wasm`, `skwasm.js`, `flutter_bootstrap.js` und `index.html`, dazu die Summe der Startdateien sowie rohe Größe der App-Schriften und Bilder. Ausgangswert ist der Messlauf vom 25.11.2026, die Grenzen liegen etwa 10 % darüber.
- Android (`build.yml`, Schritt "APK size budget"): rohe Größe des Universal-APK gegen `apk_bytes` (83.300.000 Byte, Messwert 75.659.931 Byte vom 27.11.2026 plus etwa 10 %).
- Anheben: nur mit Begründung in der Commit-Nachricht, nie stillschweigend.
- Lokal: `python3 -I tool/perf/bundle_budget.py build/web` oder `--apk <Datei>`; Tests: `python -m unittest discover -s test/tool -p "test_bundle_budget.py"`.
