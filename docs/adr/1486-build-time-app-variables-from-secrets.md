# ADR-1486: An app's build-time variables come from a manifest and GitHub secrets, on main and manual runs only

- **Status:** Proposed
- **Date:** 2026-12-21
- **Related:** #486 (this decision), #465; ADR-0015, ADR-1059, ADR-1066, ADR-1083, ADR-1462

## Context

SSS embeds `assets/.env` at compile time (`sss.bas`: `$EMBED:'assets/.env':'ENVCONFIG'`, ADR-0015). `src/sys/telemetry.bas` reads `KEY=value` lines from it and recognises `DB_URL` and `DB_KEY`; with both empty or the file empty, networking stays inert, and the file must exist for `$EMBED`. SSS's own CI writes it from its secrets. `scripts/sss-game.sh` linked a launch tree of the read-only SSS checkout and wrote an empty `assets/.env` into the tree's own `assets/`, so every CI build of SSS, and so every artifact and every page, had no credentials.

What was established:

- Every SSS artifact is built from `build/sss-game`: the macOS executable (`scripts/macos-sss.sh` through `make sss-game`), the web page (`scripts/sss-web.sh`, which calls `scripts/sss-game.sh --root-only`), and the iOS, Android, Switch, Vita, Wii U and Steam Deck builds from `build/sss-game/sss.c` or the program it made.
- `scripts/sss-determinism.sh` builds from its own clone and keeps `assets/.env` empty; SSS's determinism check requires that.
- `ci.yml` runs on pushes to `main`, pull requests (forks included) and manual runs. GitHub does not give a fork's pull request the repository's secrets; a same-repository pull request would get them, and its page preview is public.
- The Linux jobs run every step in a container (ADR-1083), which receives only the environment variables `scripts/dev.sh` names.
- SSS's `server/README.md` says `DB_KEY` is not a secret: it is a shared key that the game sends, so it is readable from the shipped program.
- Every native build is made with `HTTP=none` (ADR-1059, ADR-1462, #465), so a native binary with credentials still makes no request. The browser build has `fetch` (ADR-1067) and the Worker must answer with CORS headers for a page on another origin to reach it.

## Decision

1. **A manifest per app**, `tools/apps/APP/build-vars`: `[path]` lines name a generated file relative to the app root, and `KEY=ENVVAR` lines under it name the lines to write, `KEY=<value of $ENVVAR>`. SSS's declares `assets/.env` with `DB_URL=SSS_DB_URL` and `DB_KEY=SSS_DB_KEY`. Another app adds its own manifest and variable names; nothing else changes.
2. **`scripts/app-build-vars.sh MANIFEST APPROOT`** writes the files. A variable that is unset or empty gives `KEY=`; when every variable of a file is unset or empty the file is empty, so a build with no variables is byte-identical to the build before this mechanism. A value with a line break is an error. Files are mode 600 and replace what is there; a file whose directory resolves outside the app root is refused, so the read-only SSS checkout is never written. Values are never printed. `scripts/app-build-vars.sh --names` lists the variable names, which `scripts/dev.sh` passes into the container by name, so a value is not in the engine's command line.
3. **`scripts/sss-game.sh` calls it** for the launch tree's `assets/.env` in place of the empty file. `scripts/sss-determinism.sh` is unchanged and stays empty.
4. **`ci.yml` sets `SSS_DB_URL` and `SSS_DB_KEY` from the secrets of those names only when the event is not `pull_request`**, that is on pushes to `main` and manual runs, and only on the steps that build what is published: the macOS executable, the iOS, Android, Steam Deck, Switch, Vita and Wii U builds and the web page's build. Pull request builds and the pull request previews on Pages have empty values, whoever opened the pull request. The secrets are set by a person in the repository's settings (`gh secret set SSS_DB_URL -R theraccoonbear/QBooster`, or Settings, Secrets and variables, Actions); the workflow and the scripts never read, set or list them.
5. **`scripts/app-build-vars-test.sh`**, part of `make test`, checks the empty file with no variables, the exact content with them, the refusal of a line break, that no value reaches standard output or error, the mode, and that nothing is written outside the app root.

## Consequences

- The credentials are in the published binaries and pages and are readable by anyone who downloads them, which SSS accepts for `DB_KEY`. They are never in a pull request's build, a fork's, or a preview.
- The `web` job builds the page once, with the values on `main`, and runs its tests on that build; the pages job publishes the same files. The macOS, iOS and the other jobs likewise run their SSS tests on the build they publish. Native builds make no request (`HTTP=none`), so the values take effect on each platform as an HTTP backend lands (#465); the browser also needs the Worker to send CORS headers.
- A secret that is not set gives an empty value, so a repository without them builds exactly as before.
- The GitHub secrets are visible to the steps that name them, not to the other steps of the job.

## Evidence

- `scripts/app-build-vars-test.sh` (`make test`).
- `tools/apps/sss/build-vars`, `scripts/sss-game.sh`, `.github/workflows/ci.yml` (steps with `SSS_DB_URL` and `SSS_DB_KEY`).
