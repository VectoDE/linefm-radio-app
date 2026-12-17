# GitHub workflows (owner activation required)

The GitHub App installation used for automation has no `workflows`
permission (creating `.github/workflows/*.yml` through it returns
`403 Resource not accessible by integration`), so these workflow files are
delivered here instead of under `.github/workflows/`.

Owner: either grant the app the Workflows permission, or move each `*.yml`
in this folder to `.github/workflows/` (same filenames) in the GitHub web
UI. Until then this automation is **not active**.

- `branch-cleanup.yml` — deletes only provably merged branches (a merged
  proposed change in this repository plus a branch tip unchanged since the
  merge). It never deletes `main`, the default branch, protected branches,
  branches with an open proposed change, or unmerged branches; long-lived
  asset branches without merged proof are kept as well. Also enable
  "Automatically delete head branches" under Settings > General >
  "Pull requests".
