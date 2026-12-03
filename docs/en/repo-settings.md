# Repository settings and checklist per batch

Everything on GitHub that a change proposal cannot review (description, topics, homepage, merge options, rulesets, milestones, discussion categories, pinned tickets) is kept as a target state in [.github/repo-settings.json](../../.github/repo-settings.json). The `repo-settings.yml` workflow compares the target state with the live settings every Monday and whenever the file changes. If something differs, the run fails.

German version: [repo-settings.md](../de/repo-settings.md)

## What is checked

| Key | Meaning |
|---|---|
| `description`, `homepage` | exactly this text |
| `topics` | these topics must be set, more are allowed |
| `flags` | repository fields with a fixed value, for example `has_discussions`, `allow_squash_merge`, `delete_branch_on_merge` |
| `rulesets` | these rulesets must exist |
| `milestones` | these milestones must exist |
| `discussion_categories` | these categories must exist |
| `min_pinned_issues` | at least this many pinned tickets |

Check locally (with a signed-in GitHub CLI): `python3 tool/check_repo_settings.py --repo VectoDE/linefm-radio-app`. Check only the file itself: `--validate`.

## When a setting should change

1. Change the setting on GitHub.
2. Update the target state in `.github/repo-settings.json` in the same change proposal.
3. Update the documentation that names the setting in the same change proposal.

The other way round (file first, setting second) applies to things the workflow cannot set itself, such as new discussion categories: the file names the target state, the operator creates the category in the web interface, the next run turns green.

## Checklist per batch of changes

What cannot be checked automatically is listed here. Go through it after every batch:

- [ ] Wiki: the `Wiki sync` run on `main` is green and the wiki state belongs to the latest merge.
- [ ] README (German and English): badges, date, screenshots and links are current (CI checks this).
- [ ] Discussions: release announcement posted, new questions moved into the FAQ.
- [ ] Project: every ticket and change proposal has status, area, priority, size and target release.
- [ ] Milestones: finished tickets assigned, milestone closed when everything is done.
- [ ] Repository settings: the `Repository settings` run is green.
- [ ] Inventory of GitHub features: new features that help the repository are added.
