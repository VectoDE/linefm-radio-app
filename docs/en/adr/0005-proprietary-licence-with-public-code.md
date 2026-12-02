# ADR 0005: Proprietary licence with public code

German original: [0005-proprietary-licence-with-public-code.md](../../adr/0005-proprietary-licence-with-public-code.md).

Status: accepted
Source: decisions 42 and 43 of the owner (18.11.2026)

## Context

The repository is public, so that listeners and reviewers can see what the app does and so that free repository services (Scorecard, code scanning) can run. Trademarks, logos and the icon belong to the operator.

## Decision

The source code is visible but not freely licensed: all rights reserved (`LICENSE`). Trademarks, names and logos are expressly excluded and belong to their respective operators. There is no open-source licence.

## Consequences

- Third parties may not use, modify or redistribute the code.
- The OpenSSF Best Practices badge requires a free licence. It is therefore structurally out of reach and is honestly listed as not met ([SECURITY.md](../../../SECURITY.md) (German)).
- Flathub and other channels check the licence. A non-free licence can be an obstacle there. This must be clarified at submission.
- The licences of the dependencies apply independently ([THIRD-PARTY-LICENSES.md](../third-party-licenses.md)).

## Rejected alternatives

Open-source licence (for example GPL or MIT): would give the badge but let anyone reuse the code. The owner decided against it. Private repository: rules out free review services and transparency. Both rejected.
