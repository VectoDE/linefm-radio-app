# Flathub: Domain bestätigen (DNS-TXT-Eintrag)

Diese Anleitung beschreibt, wie die App `de.linefm.app` bei Flathub als „verifiziert“ gekennzeichnet wird. Entscheidung des Inhabers: Die Bestätigung läuft über einen DNS-TXT-Eintrag auf `linefm.de`. Der Ablauf folgt der Flathub-Dokumentation: <https://docs.flathub.org/docs/for-app-authors/verification> (abgerufen am 29.11.2026).

## Worum es geht

Flathub zeigt einen Haken, wenn der Herausgeber einer App nachweist, dass ihm die Domain gehört, die in der App-ID steckt. Die App-ID `de.linefm.app` führt zur Domain `linefm.de`, nicht zu `app.linefm.de`. Der Eintrag gehört deshalb in die DNS-Zone von `linefm.de`.

Ohne Bestätigung ist die App bei Flathub trotzdem installierbar, sie trägt nur den Haken nicht. Die Bestätigung gehört zum Go-live der Linux-Fassung.

## Voraussetzung: erst die Aufnahme

Das Token gibt es erst, wenn Flathub die App aufgenommen hat. Vorher lässt sich nichts bestätigen.

1. Die Einreichung gegen `flathub/flathub` ist durch (siehe [packaging/flathub/README.md](../packaging/flathub/README.md)).
2. Flathub schickt bei Aufnahme eine Einladung zum App-Repository (`flathub/de.linefm.app`). Wer sie nicht bekommt, bittet per Ticket im Repository `flathub/flathub` darum.
3. Die Person, die das Token abruft, braucht ein Flathub-Konto mit Zugriff auf dieses Repository.

## Schritte

1. Bei <https://flathub.org> anmelden, „Developer Portal“ öffnen, die App `de.linefm.app` wählen, „Verification“ anklicken.
2. Das angezeigte Token kopieren. Es gehört zur App und ändert sich nicht. Es ist kein Geheimnis, denn der Eintrag ist öffentlich lesbar.
3. Beim DNS-Anbieter von `linefm.de` einen TXT-Eintrag anlegen:

   | Feld | Wert |
   |---|---|
   | Name | `_flathub.linefm.de` (viele Oberflächen verlangen nur `_flathub`) |
   | Typ | TXT |
   | Wert | Token aus dem Developer Portal, ohne Anführungszeichen und Leerzeichen |

   Bestehende TXT-Einträge der Domain bleiben unberührt, kein anderer Eintrag wird entfernt. Kommen später weitere Flathub-Apps unter `linefm.de` dazu, wird jedes Token als eigener TXT-Wert zum selben Namen hinzugefügt.
4. Warten, bis der Eintrag sichtbar ist (DNS-Änderungen brauchen etwas Zeit), und prüfen:

   ```bash
   dig +short TXT _flathub.linefm.de
   nslookup -type=TXT _flathub.linefm.de
   ```

   Erwartet: Das Token erscheint in der Antwort. Unter Windows geht `nslookup`; `dig` gibt es dort nur nachinstalliert.
5. Im Developer Portal die Prüfung anstoßen. Bei Erfolg zeigt die App-Seite auf Flathub den Verifiziert-Haken.

Ob und wie oft Flathub den Eintrag später erneut prüft, steht in der Dokumentation nicht. Deshalb den Eintrag dauerhaft stehen lassen. Wird er entfernt, kann die App den Haken verlieren.

## Wer setzt den Eintrag

Wer den DNS-Zugang für `linefm.de` hat (Registrar oder DNS-Hoster). Das Repository hält nicht fest, wer das ist; vor der Einreichung klären. Der Entwickler liefert das Token und prüft mit `dig` oder `nslookup`.

| Aufgabe | Zuständig |
|---|---|
| Einreichung bei Flathub vorbereiten | Entwickler |
| Token im Developer Portal abrufen | Person mit Zugriff auf das Flathub-Repository der App |
| TXT-Eintrag setzen und stehen lassen | Person mit DNS-Zugang für `linefm.de` |
| Eintrag prüfen, Prüfung im Portal anstoßen | Entwickler |

## Erinnerung beim Go-live

- [ ] Flathub hat die App aufgenommen, Einladung zum App-Repository angenommen.
- [ ] Token aus dem Developer Portal liegt vor.
- [ ] TXT-Eintrag `_flathub.linefm.de` gesetzt, `dig`/`nslookup` zeigt das Token.
- [ ] Developer Portal zeigt „verifiziert“.
- [ ] Eintrag bleibt dauerhaft bestehen.

---

## English

This guide explains how the app `de.linefm.app` gets the "verified" mark on Flathub. Owner decision: verification uses a DNS TXT record on `linefm.de`. It follows the Flathub documentation: <https://docs.flathub.org/docs/for-app-authors/verification> (retrieved 2026-11-29).

### Background

Flathub shows a check mark when the publisher proves that they own the domain behind the app ID. The ID `de.linefm.app` maps to `linefm.de`, not `app.linefm.de`, so the record belongs in the DNS zone of `linefm.de`.

Without verification the app is still installable from Flathub; it only lacks the mark. Verification is part of the Linux go-live.

### Prerequisite: acceptance first

The token exists only after Flathub has accepted the app.

1. The submission to `flathub/flathub` is done (see [packaging/flathub/README.md](../packaging/flathub/README.md)).
2. On acceptance Flathub sends an invitation to the app repository (`flathub/de.linefm.app`). If it does not arrive, ask via a ticket in `flathub/flathub`.
3. Whoever fetches the token needs a Flathub account with access to that repository.

### Steps

1. Sign in at <https://flathub.org>, open the Developer Portal, pick `de.linefm.app`, click "Verification".
2. Copy the token. It belongs to the app and does not change. It is not a secret, since the record is publicly readable.
3. Create a TXT record at the DNS provider of `linefm.de`:

   | Field | Value |
   |---|---|
   | Name | `_flathub.linefm.de` (many consoles only want `_flathub`) |
   | Type | TXT |
   | Value | Token from the Developer Portal, without quotes or spaces |

   Existing TXT records of the domain stay untouched; remove nothing. If more Flathub apps live under `linefm.de` later, add each token as a separate TXT value on the same name.
4. Wait until the record is visible (DNS changes take some time to propagate) and check:

   ```bash
   dig +short TXT _flathub.linefm.de
   nslookup -type=TXT _flathub.linefm.de
   ```

   Expected: the token appears in the answer. On Windows use `nslookup`; `dig` must be installed separately.
5. Trigger the check in the Developer Portal. On success the Flathub app page shows the verified mark.

The documentation does not say whether or how often Flathub re-checks the record later. Leave it in place permanently; if it is removed, the app may lose the mark.

### Who sets the record

Whoever has DNS access for `linefm.de` (registrar or DNS host). The repository does not record who that is; clarify before submitting. The developer supplies the token and verifies with `dig` or `nslookup`.

| Task | Owner |
|---|---|
| Prepare the Flathub submission | Developer |
| Fetch the token in the Developer Portal | Person with access to the app's Flathub repository |
| Set the TXT record and keep it | Person with DNS access for `linefm.de` |
| Check the record, trigger the check in the portal | Developer |

### Go-live reminder

- [ ] Flathub accepted the app, invitation to the app repository accepted.
- [ ] Token from the Developer Portal is at hand.
- [ ] TXT record `_flathub.linefm.de` set, `dig`/`nslookup` shows the token.
- [ ] Developer Portal shows "verified".
- [ ] Record stays in place permanently.
