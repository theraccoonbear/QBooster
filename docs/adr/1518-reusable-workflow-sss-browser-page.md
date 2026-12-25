# ADR-1518: A reusable workflow builds SSS's browser page for any SSS commit with a pinned QBooster commit

- **Status:** Proposed
- **Date:** 2026-12-24
- **Related:** #518 (this decision); ADR-1062, ADR-1066, ADR-1083, ADR-1486

## Context

SSS's own CI needs its browser page built for the commit under test. The build needs QBooster, the dev image's emscripten stage and the SSS checkout inside the QBooster root (`scripts/sss-web.sh` refuses a checkout outside it, because the container sees only that tree). A caller must be able to pin the QBooster side exactly, so a page is reproducible from two commit SHAs.

What was established from GitHub's documentation:

- The `github` context in a called workflow is the caller's ("the `github` context is always associated with the caller workflow", [reusing workflow configurations](https://docs.github.com/en/actions/reference/workflows-and-actions/reusing-workflow-configurations)). So `github.workflow_sha`, `github.repository` and an `actions/checkout` with no `repository` all name the caller; the QBooster checkout has to be explicit.
- The `job` context describes the workflow file that defines the job: `job.workflow_sha` is "the commit SHA of the workflow file that defines the current job", `job.workflow_repository` is "the `owner/repo` of the repository containing the workflow file that defines the current job", and `job.workflow_ref` "refers to the reusable workflow file" for a reusable workflow ([contexts reference](https://docs.github.com/en/actions/reference/workflows-and-actions/contexts)). A caller that writes `uses: theraccoonbear/QBooster/.github/workflows/sss-web.yml@<SHA>` therefore gets that SHA in `job.workflow_sha`.
- The called workflow's `GITHUB_TOKEN` permissions can only be the same or more restrictive than the caller's, and it can read `github.token` and `secrets.GITHUB_TOKEN`.

Not verified: the contexts' behaviour for a call from another repository could be run only after this change merged; the CI of this repository calls the workflow with `./`, where `job.workflow_sha` is the commit being tested. The input `qbooster_ref` exists as the fallback: if `job.workflow_sha` is ever empty the job stops with a message naming it, and the caller sets `qbooster_ref` to the SHA it pins.

## Decision

`.github/workflows/sss-web.yml` is a reusable workflow (`on: workflow_call` only).

**Inputs.** `sss_ref` (required): the SSS commit SHA or ref. `sss_repository` (optional, default `theraccoonbear/Super-Spaceguy-Shooter`). `qbooster_ref` (optional, default empty): the QBooster commit to use instead of `job.workflow_sha`; leave it empty.

**Secrets (both optional).** `SSS_DB_URL` and `SSS_DB_KEY`, embedded in the page through `tools/apps/sss/build-vars` (ADR-1486). Absent or empty, the build succeeds and telemetry is inert.

**Outputs.** `artifact` (always `sss-web`) and `qbooster_sha` (the QBooster commit checked out).

**Artifact.** `sss-web`: the contents of `build/web` at its root, with no folder around them: `index.html`, `page.js`, `config.js`, `jspi/`, `asyncify/`, `sss.data`, `sss.data.js` and `sizes.txt`. Every URL in it is relative, so it can be served from any subpath (ADR-1066).

**Layout.** QBooster is checked out at the workspace root, at `job.workflow_sha` of `job.workflow_repository`, so `./.github/actions/dev-image` and every script resolve as in `ci.yml`. SSS is checked out at `build/sss` (inside the QBooster root, as `scripts/sss-web.sh` needs) and passed as `SSS_DIR`. `scripts/sss-web-check.sh --source` fails the job at once when `sss_ref` has no `sss.bas`, `src/` or `assets/`; `--site` checks the built page before it is uploaded. The build is `QBOOSTER_DEV_TARGET=emscripten SSS_DIR=build/sss scripts/dev.sh make TARGET=wasm web`, the same as `ci.yml`'s web job, with `QBOOSTER_ENGINE=docker`.

**Permissions.** `contents: read` only. No Pages deploy and no write token. The caches the workflow uses need no `GITHUB_TOKEN` permission.

**Consumer.** Pin a QBooster commit SHA, never `main` or `nightly`:

```yaml
jobs:
  web:
    uses: theraccoonbear/QBooster/.github/workflows/sss-web.yml@<QBooster commit SHA>
    with:
      sss_ref: ${{ github.sha }}
    secrets:
      SSS_DB_URL: ${{ secrets.SSS_DB_URL }}
      SSS_DB_KEY: ${{ secrets.SSS_DB_KEY }}
  after:
    needs: web
    runs-on: ubuntu-24.04
    steps:
      - uses: actions/download-artifact@v4
        with:
          name: ${{ needs.web.outputs.artifact }}
          path: site
```

Moving the pin is how an SSS commit adopts a newer QBooster; the page is then reproducible from the two SHAs (`needs.web.outputs.qbooster_sha` records the QBooster one).

**This repository's CI** calls the workflow with the commit in `sss.ref` (jobs `sss-web-reusable`, `sss-web-ref`), downloads `sss-web` and runs `scripts/sss-web-check.sh --site` on it (`sss-web-reusable-check`); the three are in the "All checks pass" gate. Nothing is deployed by these jobs; the `site` job (ADR-1550) embeds the same artifact at `apps/sss/` of the Pages site, and `sss-web-reusable` is then given the telemetry secrets on pushes to `main`. The existing `web` job is unchanged: it also runs `web-test` and feeds the pages job, which the reusable workflow does not.

## Consequences

- The page is built twice per run of this repository's CI (the `web` job and the reusable call); the dev image comes from the cache, the emscripten builds are not cached across the two. Folding the `web` job into a call of the reusable workflow would need `web-test` to run beside it and the `build/web-test` screenshots to be uploaded; that is left alone.
- A caller that sets no secrets gets a page with telemetry off. Credentials are embedded in the page and readable by anyone who loads it (ADR-1486).
- A caller on a private repository passes its own token to the SSS checkout; QBooster is public.

## Evidence

- `scripts/sss-web-check-test.sh` (part of `make test`): the source and site checks on fixtures.
- CI jobs `sss-web-reusable` and `sss-web-reusable-check` on the pull request that adds this ADR.
