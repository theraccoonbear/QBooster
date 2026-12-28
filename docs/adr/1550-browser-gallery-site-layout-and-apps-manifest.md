# ADR-1550: The Pages site is a gallery of apps: layout, the apps manifest, the shared runtime and the redirect for old SSS links

- **Status:** Accepted
- **Date:** 2026-12-25
- **Related:** #550 (this decision; phase 1 and the manifest part of phase 2), #549, #316; ADR-1066, ADR-1067, ADR-1486, ADR-1511, ADR-1518

## Context

The Pages site (`gh-pages` root) and each pull request's preview (`gh-pages/pr-N/`) were one page: SSS (ADR-1066). Further programs are to be playable from the same site, each built by CI, and only those whose licence allows publication may be published (#549 decides which). SSS stays the showcase: it is the project's first program and is featured on the front page.

Facts established in this change:

- `page.js` names every file it loads relative to the document (`config.js`, `NAME.data.js`, `jspi/NAME.js`), so only the one `<script src>` in `index.html` has to change for the page code to live elsewhere. `touch.js` and `browser.js` are inside the wasm builds, not loaded by the page.
- The kept directories' databases are named `qbooster:` + the page's directory (`new URL('.', location.href).pathname`) + `:` + the mount point (`runtime/backends/browser/browser.js`, ADR-1067; since its #737 amendment one database for all of them, with `files` in place of the mount point). Two apps at `/apps/a/` and `/apps/b/` therefore never share a database, even with the same persisted path `/home/web_user`. SSS's databases on `main` are named after `/QBooster/` (and `/QBooster/pr-N/` on a preview); at `/QBooster/apps/sss/` they would have a new name and saved games would not carry over.
- The reusable workflow's artifact `sss-web` (ADR-1518) is a self-contained page: `index.html`, `page.js`, `config.js`, `jspi/`, `asyncify/`, `sss.data`, `sss.data.js`, `sizes.txt`.
- GitHub Pages serves static files; whether it can redirect was not established, so the redirect is a script in the page.

## Decision

### Site layout

```
/                      gallery: index.html, gallery.js, gallery.css, apps.json
/apps/NAME/            one app: index.html, config.js, jspi/, asyncify/, NAME.data(.js), sizes.txt
/runtime/page.js       the one copy of the page code
```

An app's `index.html` loads `../../runtime/page.js`; `config.js` stays per app. The JSPI and Asyncify builds stay per app (the wasm embeds the program). The mechanism choice, `?wasm=`, `?args=`, `?console=`, `?scale=`, `?touch=` and the page-hidden sentinel behave the same for every app because they live in the one `page.js` and in `browser.js`. A preview is the same site under `pr-N/`, every link relative.

- `scripts/web-build.sh --runtime-dir URL` makes a build whose page loads `URL/page.js` and has no `page.js` of its own. The default is today's behaviour, a page directory with its own copy, which is what the stand-alone build (`build/web`, `make sss-web`) and every test other than the site's keep.
- `scripts/web-runtime-link.sh [--storage-up N] DIR URL` does that rewrite on an existing page directory (`web-build.sh` calls it; the site assembly calls it on the reusable workflow's artifact).
- `scripts/web-site.sh [--out DIR] NAME=PAGE_DIR...` assembles `build/site` from the manifest and the built pages. A page's own `page.js` must be byte-equal to this checkout's `runtime/backends/browser/page.js`, so the shared copy is what the app was built with.

### The apps manifest

`apps/apps.json` (JSON: the gallery, the workflow and the check read it with no parser dependency beyond `jq`, which the dev image and the runners have). One entry per app: `name` (the path segment), `title`, `description`, `featured`, `issue`, `publishable`, `licence` (`text`, the licence line quoted, and `url`), `source`, `entry`, `data`, `program`, `persist`, `build_vars`, `args`, `storage_key_up`, `size_budget_mb`. `source.kind` is `pin` (`ref_file`, `fetch`: a pinned third-party program), `in-repo` (`path`) or `reusable` (`workflow`, `ref_file`: SSS, built by `.github/workflows/sss-web.yml`). Only SSS is listed; the fields that describe a build from source (`entry`, `data`, `program`, `persist`, `build_vars`, `args`) are the inputs of the matrix build of phase 2, and SSS's are those `scripts/sss-web.sh` passes today.

`scripts/apps-check.sh` (part of `make test` through `scripts/apps-check-test.sh`) fails when: a name is repeated or malformed; a `publishable` entry lacks a quoted licence line or an https licence address; a pinned or reusable source's ref file does not hold a 40-digit SHA, its workflow or fetch script is missing; an in-repo path does not exist; the size budget is not a positive number. `--site DIR` fails when: the gallery files or `runtime/page.js` are missing; `apps.json` of the site or the directories under `apps/` differ from the publishable entries (so a non-publishable app cannot reach the site); an app has its own `page.js` or does not load `../../runtime/page.js`; an app exceeds its budget; the site exceeds `SITE_MAX_MB` (default 400).

SSS's licence line is the heading of the GPL-3.0 text in its `LICENSE` at the pinned commit ("GNU GENERAL PUBLIC LICENSE Version 3, 29 June 2007"), linked at that commit (since ADR-1773 at the commit the published page was built from, which is newer than the pin). Its assets carry their own licences (THIRD_PARTY_NOTICES.md).

### The gallery

`index.html`, `gallery.css`, `gallery.js` under `apps/gallery/`: plain HTML, CSS and JavaScript with no dependency, in the dark look of the program page. The first `featured` entry of `apps.json` is the hero (title, description, a "Play" link to `apps/NAME/`, the licence link); the others are a grid. Text is inserted as text. A `<noscript>` link leads to SSS. There is no screenshot: no binary is committed, and the hero is the live link.

### SSS: embedded, through the reusable workflow's artifact

The `site` job of `ci.yml` downloads the artifact of `sss-web-reusable` (ADR-1518) and places it at `apps/sss/`. `sss-web-reusable` is also given the telemetry credentials on pushes to `main` (and none on pull requests), as the `web` job's page had them (ADR-1486). The `web` job is unchanged (it still runs `web-test`) and still uploads the artifact `web`, but the `pages` job now publishes the artifact `site`, after both jobs pass.

### Compatibility of existing links

Links to `https://theraccoonbear.github.io/QBooster/` and `.../pr-N/` with `?wasm=`, `?args=`, `?console=`, `?scale=` or `?touch=`, or with a fragment, go to `apps/sss/` with the same query and fragment (`location.replace` in a script at the head of the gallery's `index.html`; relative, so it works in `pr-N/`). The redirect stays. Without those, the gallery shows. Files directly under the root (`page.js`, `sss.data`, `jspi/`) are no longer produced: a search of the repository found no link to them (README, ADRs and scripts name `build/web`, not the site's files). Files of the old layout already on `gh-pages` stay (`keep_files`) until someone removes them; removing them is a commit to `gh-pages` and is not part of this change.

### Storage

Databases are per page directory, so a second app has its own. For SSS the saves must keep their names: `config.js` of `apps/sss/` gets `qbrtConfig.storageUp = 2` (written by `web-site.sh` from the manifest's `storage_key_up`), and `page.js` then names the databases after the directory two levels up: `/QBooster/` on `main`, `/QBooster/pr-N/` on a preview, as before. Any other app has no `storageUp` and keeps `/QBooster/apps/NAME/`.

### Tests

- `scripts/apps-check-test.sh` (`make test`): manifest checks, the link rewrite and the assembly, on fixtures (a licence missing, a non-https licence address, a bad ref, a missing path, a duplicate, a non-publishable app present in the site, an over-budget app, an app with its own `page.js`).
- `scripts/web-site-test.sh` (CI job `site`, in the emscripten stage with headless Chrome, both builds): the gallery stays at its URL, lists SSS as the hero, its link and the shared runtime load; `/site/?args=--no-telem&wasm=MECH` ends at `/site/apps/sss/` with both parameters, starts, keeps its saves in the database named after the site's root, and a fragment-only link reaches `apps/sss/` with the fragment; `/site/apps/sss/` runs SSS for 600 frames with audio. The site is served under a sub-path (`/site/`), as a preview is under `pr-N/`.

## Consequences

- One preview is the whole site; with SSS alone it is the same size as before, less one `page.js`; each further app adds its own two builds and data.
- The `site` job adds a runner (the dev image from cache, one SSS run per mechanism) beside the existing ones; the SSS page is built once by `sss-web-reusable` for the site and once by `web` for `web-test`, as before this change.
- The main site's address `https://theraccoonbear.github.io/QBooster/` is the gallery; SSS is at `.../apps/sss/`.

## Not done here (rest of #550)

- `scripts/web-apps.sh` and a matrix job building apps from the manifest's `source` fields (phase 2; SSS is the only app and comes from the reusable workflow, so nothing would use it).
- A second and third app (phase 3), previews that rebuild only changed apps and link to `main`'s copy for the rest (phase 4), non-publishable apps built and tested but excluded, with their own exclusion check in CI (phase 5; the exclusion rule itself is already enforced by `apps-check.sh --site` and tested on a fixture).
- A cap on preview sizes and a measurement of `gh-pages` growth.

## Evidence

- `scripts/apps-check-test.sh`, `make test`.
- CI jobs `site` and `pages` on the pull request for this change, and its preview.
