# Configuration: Trustpilot

The full configuration guide is German: [Configuration](../CONFIGURATION.md). This page summarises the Trustpilot switch for English readers.

Trustpilot is built in everywhere and stays invisible until a real `config/trustpilot.yaml` is committed (template: `config/trustpilot.example.yaml`). It is the only source: the former `TRUST_TRUSTPILOT_URL` setting in `app.yaml` and in the GitHub variables is gone.

```yaml
profileUrl: "https://www.trustpilot.com/review/linefm.de"
businessUnitId: "<24 hexadecimal characters>"
templateId: "<24 hexadecimal characters>"
```

| Level | Condition | What appears |
|---|---|---|
| Off | file missing, empty, or empty `profileUrl` | Nothing: no link, widget, badge, consent or privacy text, and a strict CSP |
| Link | `profileUrl` only | "Rate LINEFM on Trustpilot" in the settings (opens the profile only after a tap), a plain link in the footer of the loading page, the badge in both READMEs, a paragraph about the link in the privacy policy |
| Widget | `profileUrl`, `businessUnitId` and `templateId` | additionally, web version only: a separate consent (dialog at start, switch in the settings, withdrawal reloads the page once), then the TrustBox in the About section; the CSP allows `widget.trustpilot.com` in `script-src` and `frame-src`; a section about the widget in the privacy policy |

- Check: `dart run tool/check_config.dart`. An empty real file is valid and means off.
- Build values: `tool/check_config.dart --defines` and `.github/actions/write-config` read the file; `tool/web_postbuild.dart` derives the link and the CSP.
- README badge: `python3 tool/trustpilot_readme.py --write` sets or removes it between the `trustpilot:start` and `trustpilot:end` markers; without options it only checks, and CI runs that.
- Privacy policy: the provider keys `trustpilot` and `trustpilot-widget` switch the blocks. The wording is a draft and needs a lawyer's review ([Material for the lawyer](../LAWYER-BRIEFING.md), German).
- Account, profile and picking a free-plan widget: [Setup, step 11.2](../SETUP.md) (German).
