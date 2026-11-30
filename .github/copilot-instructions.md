# Instructions for Copilot

LINEFM Radio is a Flutter app (Android, iOS, macOS, Windows, Linux, web) for the LINEFM stations. The source is visible but all rights are reserved (see LICENSE). The rules below apply to every suggestion and every review comment.

## Language

- Code is English: identifiers, comments, log messages, test names, commit messages, branch names.
- GitHub Actions files are English only (`python3 tool/check_english_ci.py`).
- File names, identifiers, comments and test names are English (`python3 tool/check_english_code.py`); user-facing texts stay in the ARB files.
- Documentation exists in German and English. A change to a page in `docs/de/` has a matching change in `docs/en/` and the other way round.
- User-facing strings go into the ARB files in both languages. Never hard-code visible text.

## Files describe behaviour, not the tracker

- No tracker numbers, no tracker vocabulary and no review-finding IDs in code, tests, comments, docs or configs. Write "ticket" or "change proposal", or describe the behaviour. `python3 tool/check_no_issue_refs.py` fails the build otherwise.
- References to tickets belong into commit messages, branch names and the tracker.

## Code

- Dart files under `lib/` and `test/` stay at 400 lines or fewer (`python3 tool/check_file_lines.py`). Split instead of growing a file.
- Follow the existing structure (`lib/app`, `core`, `data`, `domain`, `features`, `platform`, `services`, `ui`). Import `package:material_ui/material_ui.dart`.
- No new dependency without a reason. No secrets, keys or personal data in code, commits or logs.
- Every control needs a name for screen readers and must work with the keyboard.
- Pin GitHub Actions to a full commit SHA with the version as a comment. Give workflows `permissions: {}` and grant per job only what the job needs.

## Checks that must be green

- `dart format --set-exit-if-changed .`, `flutter analyze --fatal-infos`, `flutter test`.
- Run tests with a single worker (`flutter test --concurrency=1`) to avoid flaky timing on shared runners.
- Warnings are failures. Any warning or error in a job log or annotation fails the run through the log gate; fix the cause instead of adding an allow-list entry.

## Commits and change proposals

- Conventional Commits in English (`feat:`, `fix:`, `docs:`, `ci:`, `chore:`), small and reviewable.
- No lines that mark text as machine-generated and no co-author trailers for tools or assistants in commits, change proposals, comments, releases or documents.
