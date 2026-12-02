# Incidents and outages

German original: [INCIDENT.md](../operations/INCIDENT.md).

What to do when the web version is unreachable, the app misbehaves or a security vulnerability is reported. Normal operations: [runbook.md](runbook.md). Reporting vulnerabilities: [SECURITY.md](../../SECURITY.md).

## Severity levels

| Level | Meaning | Examples | Response |
|---|---|---|---|
| S1 critical | Privacy or security breached, or the app is unusable for all users | Published credentials, tampered release, crash at startup in a published version | Immediately, the same day. Roll back or block the affected version. |
| S2 high | A main function fails and there is no workaround | Web version unreachable, no sound on any station, invalid stream address for a station | Within one working day |
| S3 medium | A function is limited, a workaround exists | Covers missing (Apple search down), title display stuck (laut.fm API down, stream running) | Within one week |
| S4 low | Cosmetic defect, single case | Wrong logo format, typo | Normal planning as a ticket |

When in doubt, pick the higher level and downgrade later.

Third-party services: if laut.fm or Apple goes down, the app cannot fix anything. It shows an error and retries. The operator then informs users only if they ask, and watches the provider's status page.

## Reporting paths

| From | To | For |
|---|---|---|
| Uptime monitor | Ticket with the label `uptime` in the repository (automatic) | Web version or laut.fm API unreachable |
| Users | GitHub Discussions, tickets, the contact address from the legal notice | Bugs, questions |
| Users, researchers | Confidential report form as described in [SECURITY.md](../../SECURITY.md) | Security vulnerabilities. **Never** as a public ticket. |
| Store consoles | Email of the developer account (Google Play, App Store Connect, Partner Center) | Rejections, policy notices, crashes reported by the console |
| Operator (LineFM Studios) | Maintainer of the repository | Decisions, external communication |

The operator's contact details are in the app's legal notice. They are deliberately not in this document.

## Procedure

1. Detect and confirm. Check the report: is the problem reproducible, which version, which platform? Create a ticket (for security vulnerabilities, work privately in the advisory instead).
2. Set the level using the table above.
3. Contain. Stop first, then fix the cause:
   - Web: roll back as described in [runbook.md](runbook.md).
   - Android, Windows, Linux: halt the staged rollout in the console, if there is one. Push a new, higher version with the old state.
   - Telemetry suspected: empty the configuration in the next build. Block the intake path on the server.
   - Credentials affected: revoke and replace the secret at GitHub and at the provider immediately, then review the history. A secret in the Git history counts as exposed, even if it was deleted later.
4. Fix. Fix through a change proposal with a test, release through the usual process (signed, with verification as in [release-verification.md](release-verification.md)).
5. Inform.
   - Security vulnerability: inform the reporter within the deadlines in SECURITY.md (acknowledgment within 7 days, assessment within 14 days) and agree the publication with the reporter.
   - Data breach involving personal data: **a lawyer or the operator's data protection advisor checks the reporting duties under Art. 33 GDPR (72 hours to the supervisory authority) and Art. 34 (data subjects).** This document does not replace that check. The app itself stores no user data on the operator's servers. Telemetry data (only with consent) can be affected.
   - Users: a note in the release notes, and for S1 also in the store descriptions and on the web version.
6. Post-incident review within five working days after S1 and S2 (template below). Create the actions as tickets with tasks.

## Post-incident review template

Create it as a ticket. The aim is learning, not blame.

```markdown
## Post-incident review: <short title>, <date>

**Level:** S1 / S2 / S3
**Duration:** from <time> to <time> (detection <time>, containment <time>, fix <time>)
**Affected:** <platforms, versions, estimated users>

### What happened
<facts in time order, without judgment>

### Cause
<technical cause, not the person>

### What helped, what was missing
- <detection>
- <containment>
- <communication>

### Actions
- [ ] <action, owner, date>
- [ ] <test or monitor that will catch it in the future>
- [ ] <document updated: RUNBOOK, threat model>
```

## Exercises

Once a year: practice rolling back to the previous version (web) and check that access to store accounts, signing keys and the domain is held by at least two people. Record the results in the runbook.
