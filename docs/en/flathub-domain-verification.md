# Flathub: verify the domain (DNS TXT record)

German original: [FLATHUB-DOMAIN-VERIFICATION.md](../FLATHUB-DOMAIN-VERIFICATION.md).

This guide explains how the app `de.linefm.app` gets the "verified" mark on Flathub. Owner decision: verification uses a DNS TXT record on `linefm.de`. It follows the Flathub documentation: <https://docs.flathub.org/docs/for-app-authors/verification> (retrieved 2026-11-29).

## Background

Flathub shows a check mark when the publisher proves that they own the domain behind the app ID. The ID `de.linefm.app` maps to `linefm.de`, not `app.linefm.de`, so the record belongs in the DNS zone of `linefm.de`.

Without verification the app is still installable from Flathub. It only lacks the mark. Verification is part of the Linux go-live.

## Prerequisite: acceptance first

The token exists only after Flathub has accepted the app. Nothing can be verified before that.

1. The submission to `flathub/flathub` is done (see [packaging/flathub/README.md](../../packaging/flathub/README.md)).
2. On acceptance Flathub sends an invitation to the app repository (`flathub/de.linefm.app`). If it does not arrive, ask via a ticket in the `flathub/flathub` repository.
3. Whoever fetches the token needs a Flathub account with access to that repository.

## Steps

1. Sign in at <https://flathub.org>, open the Developer Portal, pick `de.linefm.app`, click "Verification".
2. Copy the token. It belongs to the app and does not change. It is not a secret, since the record is publicly readable.
3. Create a TXT record at the DNS provider of `linefm.de`:

   | Field | Value |
   |---|---|
   | Name | `_flathub.linefm.de` (many consoles only want `_flathub`) |
   | Type | TXT |
   | Value | Token from the Developer Portal, without quotes or spaces |

   Existing TXT records of the domain stay untouched. Remove nothing. If more Flathub apps live under `linefm.de` later, add each token as a separate TXT value on the same name.
4. Wait until the record is visible (DNS changes take some time) and check:

   ```bash
   dig +short TXT _flathub.linefm.de
   nslookup -type=TXT _flathub.linefm.de
   ```

   Expected: the token appears in the answer. On Windows use `nslookup`. `dig` is only available there after a separate install.
5. Trigger the check in the Developer Portal. On success the Flathub app page shows the verified mark.

The documentation does not say whether or how often Flathub re-checks the record later. Leave it in place permanently. If it is removed, the app may lose the mark.

## Who sets the record

Whoever has DNS access for `linefm.de` (registrar or DNS host). The repository does not record who that is. Clarify it before submitting. The developer supplies the token and checks with `dig` or `nslookup`.

| Task | Owner |
|---|---|
| Prepare the Flathub submission | Developer |
| Fetch the token in the Developer Portal | Person with access to the app's Flathub repository |
| Set the TXT record and keep it | Person with DNS access for `linefm.de` |
| Check the record, trigger the check in the portal | Developer |

## Go-live reminder

- [ ] Flathub accepted the app, invitation to the app repository accepted.
- [ ] Token from the Developer Portal is at hand.
- [ ] TXT record `_flathub.linefm.de` set, `dig`/`nslookup` shows the token.
- [ ] Developer Portal shows "verified".
- [ ] Record stays in place permanently.
