# Release flow

From a change to the download. Checking the files: [Verify release files](release-verification.md). Store flows in detail: [Store pipelines](stores-pipelines.md).

```mermaid
flowchart LR
    V0[Proposed change] --> CI[Required checks: format, analysis, tests, scanners]
    CI --> M[Merge to main]
    M --> R[release.yml: build, sign, attest]
    R --> GR[GitHub release with checksums, SBOM, signatures]
    GR --> V[verify-release.yml]
    GR --> G[Google Play]
    GR --> MS[Microsoft Store]
    GR --> SN[Snap Store]
    GR --> FH[Flathub preparation]
    GR --> WEB[Web hosting]
    GR -.-> AP[Apple, postponed]
```

- Every merge to `main` produces a signed pre-release: `0.1.0`, then `0.1.1`, `0.1.2` and so on. A closed milestone `0.N` raises it to `0.N.0`. Once only operator tasks are open, the next one is `1.0.0-rc.N`, but only from `0.9.x` on; before that it stays in 0.x and the run summary says why. `1.0.0` only follows a release candidate.
- Without the Android upload key the release fails; an unsigned APK is never published.
- A weekly run on Monday at 05:00 UTC releases only when `main` changed since the last release; a commit that already carries a release tag is skipped. It picks up a merge whose own release run failed or was cancelled.
- A manual run (Actions, Release, Run workflow) can pin a version and a commit: the inputs `version` (for example `0.4.0`) and `ref` (the full 40-character hash of a commit on `main`) must be given together. The run fails when the tag already exists or the commit is not on `main`. It builds that commit with the current workflow files, signs and attests it exactly like a normal release, and creates the release as a pre-release that is never marked as latest. Used to create a missing release for a past merge.
- Before anything is signed, `tool/release/check_artifact_versions.py` opens the web, Windows, Linux and Android files and checks that each carries the version of the tag (build name, build number, `APP_VERSION`). A mismatch stops the release.
- Pre-releases go to no store and not to the web. That starts with `1.0.0`, after the operator's approval.
- Each store pipeline runs only when its secrets are set; otherwise it is skipped without an error ([Secrets](secrets.md)).
- Every release file has a checksum, a GitHub attestation and a cosign signature.
- Every change proposal title follows Conventional Commits (`type(scope): description`); `feat` and `fix` also need a `## Versionshinweis` section with one German sentence for users. The `pr-meta.yml` workflow checks both. The release notes start with these notes, grouped into new, improved, fixed and security; without a note, the description from the title is used.
- The notes belong to the changes in the release range: the merge commits between the last tag and the new state decide, not the time of the merge (GitHub stamps the merge a moment after the commit, which would put the last note into the next release again). `tool/release/changelog.py` writes the entry for `CHANGELOG.md` and keeps the updated file as the artifact `changelog` of the run, because the workflow may not push to `main`.
