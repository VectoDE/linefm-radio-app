# Desktop-Updater und Hinweis auf neue Web-Versionen

English version: [docs/en/desktop-updater.md](../en/desktop-updater.md)

## Wo der Updater läuft

| Ausgabe | Updater |
|---|---|
| Direkter Download von der GitHub-Release-Seite: Windows-Setup (`…-windows-x64-setup.exe`), macOS-DMG (`…-macos-setup.dmg`), Linux-AppImage (`…-linux-x64-setup.AppImage`) | ja, wenn beim Bauen eingeschaltet |
| Windows-ZIP, MSIX zum Querladen, Linux `tar.gz`, `.deb`, `.rpm` und das App-AppImage (`…-linux-x64.AppImage`) | nie. Der Build-Workflow baut diese Pakete mit `--dart-define=UPDATER_ENABLED=false`; die Einstellungen zeigen nur den Link zur Release-Seite. Nur Setup-EXE, DMG und Setup-AppImage werden mit dem Wert aus `updater.yaml` neu gebaut, und nur wenn er `true` ist |
| Store-Builds (Microsoft Store, Mac App Store, Flathub, Snap, Google Play, App Store) | nie. Jeder Store-Build setzt `--dart-define=UPDATER_ENABLED=false`; Updates kommen über den Store |
| Android, iOS | nie (Updates über den Store) |
| Web | kein Updater, sondern ein Hinweis „Neu laden“ (siehe unten) |
| Lokale Builds ohne `APP_VERSION` | nie |

Der Schalter ist der Kompilier-Wert `UPDATER_ENABLED` (Standard `false`). Er kommt aus `config/updater.yaml` (`enabled`) über `tool/check_config.dart --defines` oder die Action `write-config`. Ist er `false`, legt die App den Update-Dienst gar nicht an: keine Anfrage an GitHub. Ein `--dart-define` auf der Befehlszeile wird nach den Werten aus `--dart-define-from-file` angehängt und gewinnt deshalb.

## Ablauf mit eingeschaltetem Updater

1. 20 Sekunden nach dem Start und danach alle 12 Stunden fragt die App `https://api.github.com/repos/VectoDE/linefm-radio-app/releases` ab. Andere Repositories, Adressen oder `http` lehnt sie ab. Die Anfrage enthält keine Version, keine Geräte- oder Nutzerkennung.
2. Sie wählt die neueste Version über der installierten, die zum Kanal passt (Einstellungen → Updates, sonst `channel` aus `updater.yaml`; `auto` = Stufe der installierten Version). Entwürfe zählen nie.
3. Wie es weitergeht, entscheidet Einstellungen → Updates → „Updates automatisch installieren“ (ab Werk an). An: Eine Version, die die Prüfung im Hintergrund findet, wird von selbst geladen und geprüft (Schritte 4 bis 6). Aus, und immer nach „Jetzt suchen“: Die App **meldet** die Version nur, Laden startet erst nach „Herunterladen“. „Diese Version überspringen“ merkt sich die Version: Die Prüfung im Hintergrund meldet sie nicht wieder, eine neuere Version schon. „Jetzt suchen“ zeigt auch die übersprungene Version wieder an.
4. Beim Laden holt sie `SHA256SUMS.txt`, die Ed25519-Signatur `SHA256SUMS.txt.sig` und den Installer des Systems von `github.com`. Genau eine Weiterleitung auf `objects.githubusercontent.com` oder `release-assets.githubusercontent.com` ist erlaubt. Der Installer darf nicht größer sein als die von GitHub gemeldete Größe und höchstens 512 MiB.
5. Bevor sie eine einzige Prüfsumme liest, prüft sie `SHA256SUMS.txt.sig` (rohe 64-Byte-Signatur, Ed25519) über die unveränderten Bytes von `SHA256SUMS.txt` gegen die in der App hinterlegten öffentlichen Schlüssel (`updateSigningPublicKeysBase64` in `lib/core/update/update_policy.dart`). Ein Release ohne Signaturdatei wird gar nicht angeboten. Fehlt die Signatur, ist sie zu kurz oder falsch, bricht der Download ab („Die Signatur der Prüfsummen fehlt oder stimmt nicht“).
6. Stimmt die SHA-256-Prüfsumme nicht oder fehlt sie, wird die Datei gelöscht und nichts installiert.
7. Automatische Installation: Ist der Download geprüft, kündigt ein Hinweis die Installation an. Nach 15 Sekunden startet der Installer, außer es wurde „Nicht jetzt“ getippt oder der Schalter inzwischen ausgeschaltet; dann wartet die geprüfte Datei auf „Installieren“. Mit ausgeschaltetem Schalter startet der Installer erst nach „Installieren“ und einer Rückfrage.
8. Ohne gültige Ed25519-Signatur wird nichts installiert: Jeder Fehler in den Schritten 4 bis 6 beendet den Lauf, die Datei wird gelöscht, die Einstellungen nennen den Grund. Ausgaben ohne Updater (Stores, Pakete, Mobil, Web) laden und installieren nie etwas, egal wie der Schalter steht.

„Updates automatisch installieren: aus“ bleibt auch ohne Speicherhinweis gespeichert und übersteht „Speicher löschen“. Hat jemand Nein gesagt, installiert die App danach nie wieder von selbst.

## Herkunft: die Ed25519-Signatur

`SHA256SUMS.txt` liegt im selben Release wie der Installer. Wer ein Release verändern kann, kann beide Dateien austauschen. Die Prüfsumme allein belegt also Vollständigkeit, nicht Herkunft. Die Sigstore-Bundles (`<datei>.sigstore.json`, siehe [Release prüfen](../RELEASE-VERIFICATION.md)) prüft die App nicht: Dafür müsste sie Zertifikatskette, Workflow-Identität und das Transparenzlog Rekor selbst prüfen, und dafür gibt es kein gepflegtes Dart-Paket.

Stattdessen signiert der Release-Workflow (Job „Updater signature (Ed25519)“ in `release.yml`) `SHA256SUMS.txt` mit einem Ed25519-Schlüssel, der nur als Secret `UPDATER_ED25519_PRIVATE_KEY` in der geschützten Umgebung `release` liegt. Direkt nach dem Signieren prüft er die Signatur gegen die Schlüssel aus der App, attestiert sie und signiert sie wie jede Release-Datei mit cosign. Die App prüft mit dem reinen Dart-Paket `cryptography` (Apache-2.0), weil Darts Paket `crypto` nur Hashes kennt.

Formate:

- Secret: Base64 des rohen 32-Byte-Seeds (empfohlen). `tool/release/updater_signature.sh` nimmt auch Base64 von Seed plus öffentlichem Schlüssel (64 Byte), Base64 von PKCS#8-DER oder PEM.
- Signaturdatei `SHA256SUMS.txt.sig`: die rohe 64-Byte-Signatur, kein Base64.
- Öffentlicher Schlüssel in der App: Base64 des rohen 32-Byte-Schlüssels.

Der Updater bleibt aus (`enabled: false` in `config/updater.yaml`), bis ein signiertes Release mit einem echten Build vollständig geprüft ist.

### Von Hand prüfen (OpenSSL 3)

```sh
# öffentlicher Schlüssel aus lib/core/update/update_policy.dart
echo 'MCowBQYDK2VwAyEA' | base64 -d > pub.der   # SPKI-Präfix für Ed25519
echo 'cQV3FXDIk5h7TfcTxC7tIU/x8Z0LtHluLde6ye3GZmo=' | base64 -d >> pub.der
openssl pkeyutl -verify -pubin -keyform DER -inkey pub.der -rawin \
  -in SHA256SUMS.txt -sigfile SHA256SUMS.txt.sig
sha256sum -c SHA256SUMS.txt --ignore-missing
```

Erwartet: `Signature Verified Successfully`. Im Repository prüft `tool/release/updater_signature.sh verify SHA256SUMS.txt SHA256SUMS.txt.sig` dasselbe gegen alle hinterlegten Schlüssel.

### Schlüssel anlegen und wechseln

Anlegen (Entwickler, Rechner ohne Netz):

```sh
openssl genpkey -algorithm ed25519 -outform DER | tail -c 32 | base64   # Wert für das Secret
UPDATER_ED25519_PRIVATE_KEY='<wert>' tool/release/updater_signature.sh pubkey   # Schlüssel für die App
```

Den Wert unter `release` > Environment secrets eintragen und wie in Schritt 19.3 der Einrichtungsanleitung sichern.

Wechsel (geplant oder bei Verdacht auf Missbrauch):

1. Neues Schlüsselpaar wie oben erzeugen. Das Secret vorerst nicht ändern.
2. Den neuen öffentlichen Schlüssel neben dem alten in `updateSigningPublicKeysBase64` eintragen und diese App-Version veröffentlichen (noch mit dem alten Schlüssel signiert).
3. Ist diese Version draußen, `UPDATER_ED25519_PRIVATE_KEY` durch den neuen Seed ersetzen. Das nächste Release ist mit dem neuen Schlüssel signiert, die Übergangsversion nimmt es an.
4. Im folgenden Release den alten Schlüssel aus der Liste nehmen und den alten privaten Schlüssel samt Sicherungen vernichten.

Installationen, die älter als die Übergangsversion sind, kennen nur den alten Schlüssel. Sie lehnen neu signierte Releases ab und brauchen einmal ein Update von Hand über die Release-Seite. Ist der alte Schlüssel abgeflossen, entfällt die Übergangszeit: nur den neuen Schlüssel eintragen, das Secret sofort tauschen und Nutzer der direkten Downloads bitten, einmal neu zu installieren.

## Web: Hinweis auf eine neue Version

Der Service Worker (`web/sw.js`) installiert einen neuen Build und übernimmt die Seite. Die App fragt den Browser stündlich, ob sich `sw.js` geändert hat. Übernimmt ein neuer Service Worker eine Seite, die schon einen hatte, erscheint „Eine neue Version der App ist da“ mit „Neu laden“. Neu geladen wird nur nach dem Tippen. Diese Prüfung geht nur an den eigenen Server, nicht an GitHub.

## Datenschutz

Die Datenschutzerklärung (Abschnitt „Teilen und externe Links“) nennt die Anfrage an GitHub für die direkten Desktop-Downloads.
