# ADR-1506: A public `nightly` pre-release holds the single-file downloads of the latest green `main`

- **Status:** Proposed
- **Date:** 2026-12-23
- **Related:** #506 (this decision); ADR-1462, ADR-1486, ADR-1066, ADR-1307; THIRD_PARTY_NOTICES.md

## Context

Every build of SSS is a workflow artifact of a `ci` run. Downloading one needs a GitHub login, and artifacts expire with the repository's retention period, so a person without an account, or one who finds an old run, has nothing to download. The browser page (ADR-1066) needs no account but is one platform.

Facts that bear on the design:

- `ci.yml` is read-only by default; only the Pages jobs and `pages-cleanup.yml` write (ADR-1066). It runs on pushes to `main`, pull requests (forks included) and manual runs.
- The builds on `main` carry `SSS_DB_URL` and `SSS_DB_KEY` (ADR-1486), readable by anyone who has the file; pull request builds have them empty.
- Every `sss-*` artifact is a combined work containing GPL-3.0 code (THIRD_PARTY_NOTICES.md), and the Switch, Vita and Wii U builds contain RetroArch, also GPL-3.0. Distributing the binaries makes source availability an obligation of whoever distributes them.
- Some artifacts are one file (`sss-macos-arm64.zip`, `sss-linux-x86_64.tar.gz`, `sss.apk`, `sss-unsigned.ipa`, the native Switch `sss.nro` and Vita `sss.vpk`, `sss-windows-x86_64.zip`); the RetroArch builds of the Switch, Vita and Wii U are directory trees, because the program is a RetroArch `.nro`, `.vpk` or `.rpx` with its data beside it (`switch/sss/`, `data/sss/`, `sd/`).

## Decision

1. **One moving pre-release, tagged `nightly`.** It is the build of the latest `main` whose `ci` run was complete and green in every job; since ADR-1802 that is mostly the daily run, because a push run leaves out the tests, and with them these builds, when its files have passed already. It is not a versioned release: it has no version number, it is replaced by the next green run, and its assets are not kept.
2. **A workflow of its own, `.github/workflows/nightly.yml`**, rather than a job in `ci.yml`: `ci.yml` stays read-only at its top level and every job that writes stays easy to find; a job inside `ci.yml` would run in every pull request's run, with a condition as its only guard. The workflow triggers only on `workflow_run` of `ci` (`completed`, `branches: [main]`) and on `workflow_dispatch`. It never triggers on `pull_request`, and the job's `if` requires `conclusion == 'success'`, `head_branch == 'main'`, a head repository equal to this one and a `push`, `schedule` or `workflow_dispatch` event of the `ci` run (a manual dispatch needs `refs/heads/main` too). Its top-level `permissions` are `{}`; its one job has `contents: write` (the tag and the release) and `actions: read` (the artifacts of another run). No other workflow gains a permission. A `nightly` concurrency group serialises updates and never cancels one.
3. **The logic is `scripts/nightly-release.sh`**, which checks the run again (completed, successful, `main`, a push, daily or manual run that did not leave out the tests) before anything is downloaded, downloads the run's artifacts, builds the assets, and publishes. With `--require-newer` (the `workflow_run` path) it does nothing when the release is from a later commit than the run, so a slow older run never replaces a newer one's assets. The script is the only place that moves the tag, with `PATCH git/refs/tags/nightly` after the assets are in place.
4. **Asset names are stable**, and an artifact the run did not upload is skipped: `sss-macos-arm64.zip`, `sss-linux-x86_64.tar.gz`, `sss-windows-x86_64.zip`, `sss-android.apk`, `sss-ios-unsigned.ipa`, `sss-switch-native.nro`, `sss-switch.tar.gz`, `sss-vita-native.vpk`, `sss-vita.tar.gz`, `sss-wiiu.tar.gz`, and `SHA256SUMS` over all of them. A file artifact must hold exactly one file; a tree artifact becomes a tar.gz with a sorted file list (`zip` is not in the dev image, and no dependency is added for it; a person on Windows needs an archiver that reads tar.gz). The RetroArch builds are archives of the tree to copy to the console's storage, not a lone `.nro`, `.vpk` or `.rpx`, because the program is not playable without its data. Any artifact that is not what the table expects stops the update before the release is touched. A run that uploaded none of them leaves the release as it was.
5. **The set is replaced so that a reader never sees a half-updated one.** The first release is created as a draft, given every asset, and published. After that the new assets are uploaded under `staging-` names, then each is swapped in for the old asset of its name (a delete and a rename, two calls apart; `SHA256SUMS` last), then assets no build of this run produced are removed, then the tag moves and the notes are replaced. Between a delete and its rename one name is briefly missing, and until `SHA256SUMS` is swapped the sums name the previous files. This narrows the window to seconds and does not close it; closing it needs a release per run, which this decision does not do.
6. **Release notes come from `tools/nightly/notes.md.in`**: the QBooster commit, the SSS commit (`sss.ref` at the run's commit), the build date and run, the browser link, one "how to run" line per asset present (macOS: right-click, Open; Android: unknown sources; iOS: needs sideloading; consoles: homebrew), and the licence and source paragraph linking THIRD_PARTY_NOTICES.md at the run's commit. A platform the run did not build has no line.
7. **`scripts/nightly-release-test.sh`**, part of `make test`, runs the script against fixture artifacts and a stub `gh` that keeps a release in a directory. It checks the refusals, asset naming, the archives, `SHA256SUMS`, skipping, the notes, a first release, and the order of the replacement steps. It uses no network.

## Consequences

- **Credentials are public.** The assets are built on `main`, so they carry `SSS_DB_URL` and `SSS_DB_KEY` (ADR-1486). They are readable by anyone with the download, as they already are in the Pages build, and the release notes say so.
- **GPL source availability.** Each release names the QBooster commit, the SSS commit and, for the RetroArch builds, RetroArch's tag and commit (`tools/switch/retroarch.ref`), with links. The assets carry no licence texts (THIRD_PARTY_NOTICES.md). Because assets are replaced, the source of an older download stays reachable by those commits, not by the release. Whether linking to the sources from the notes meets each licence's wording for every bundled component is not established here; THIRD_PARTY_NOTICES.md lists components marked unverified.
- **Not signed.** macOS is not notarised, Android is signed with a debug key, the iOS file is unsigned, and the consoles need homebrew. The README and the notes say so.
- **The tag moves.** Anyone who has pinned `nightly` gets whatever is current. A `nightly` tag is a moving ref and must never be used as a version.
- **Not published until a person merges.** The workflow starts publishing on the first green `main` run after it is on `main`.

## What a person must do before a versioned release

A versioned release is a different thing from this one and is not made by this workflow: a person chooses the version and the tag, decides which artifacts are supported, signs or notarises what can be (a developer identity for macOS and iOS, a release key for Android), checks THIRD_PARTY_NOTICES.md's unverified entries and the licence-text obligations for the bundled components (including shipping licence files with the binaries), decides whether the public `DB_KEY` is acceptable in a long-lived download, and approves the tag and the publication (tags and releases are gated actions).

## Evidence

- `scripts/nightly-release-test.sh` (`make test`).
- `.github/workflows/nightly.yml`, `scripts/nightly-release.sh`, `tools/nightly/notes.md.in`.
