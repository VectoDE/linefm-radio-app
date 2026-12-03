# ADR 0004: Two languages, German and English

German original: [0004-two-languages-de-en.md](../../adr/0004-two-languages-de-en.md).

Status: accepted
Source: decision 15 of the owner (18.11.2026), confirmed on 19.11.2026

## Context

The house standard of the operator calls for 31 languages. The listeners of LINEFM are mostly German-speaking.

## Decision

The app has two languages: German and English. It follows the system language and falls back to English. German is the template (`lib/l10n/app_de.arb`). The structure allows more languages as additional ARB files without a rebuild. The exception to the house standard is stated with this reasoning in the README.

## Consequences

- Every text must exist in both languages. `flutter gen-l10n` and tests in CI check this.
- Legal texts and store texts also exist only in German and English.
- More languages cost translation, checks for text length and upkeep of the store listings. Technically they are no problem.

## Rejected alternatives

31 languages at once: high translation and review effort without a proven need. Rejected.
