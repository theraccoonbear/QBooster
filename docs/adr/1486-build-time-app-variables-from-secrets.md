# ADR-1486: An app's build-time variables come from a manifest and GitHub secrets, on main and manual runs only

- **Status:** Proposed
- **Date:** 2026-12-21
- **Related:** #486 (this decision), #492 (amendment: platform lines), #465; ADR-0015, ADR-1059, ADR-1066, ADR-1083, ADR-1343, ADR-1462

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
- The `web` job builds the page once, with the values on `main`, and runs its tests on that build; the pages job publishes the same files. The macOS, iOS and the other jobs likewise run their SSS tests on the build they publish. The macOS and Windows downloads have an HTTP backend since ADR-1509, so their values take effect on main builds; the other native builds make no request (`HTTP=none`) until their backends land (#465); the browser also needs the Worker to send CORS headers.
- A secret that is not set gives an empty value, so a repository without them builds exactly as before.
- The GitHub secrets are visible to the steps that name them, not to the other steps of the job.

## Evidence

- `scripts/app-build-vars-test.sh` (`make test`).
- `tools/apps/sss/build-vars`, `scripts/sss-game.sh`, `.github/workflows/ci.yml` (steps with `SSS_DB_URL` and `SSS_DB_KEY`).

## Amendment (#492): per-artifact platform and toolchain lines

QBooster builds of SSS report their real platform and toolchain in telemetry. `_OS$` is unchanged (ADR-1343: it matches qb64pe on Linux); each build embeds four more lines in `assets/.env`, the file that holds `DB_URL` and `DB_KEY`. Their names and values are a contract with SSS's parser, which reads them in a separate SSS change; the SSS pinned today ignores keys it does not know.

| Line | Values |
| --- | --- |
| `BUILD_OS` | `windows`, `linux`, `macos`, `ios`, `android`, `web`, `switch`, `vita`, `wiiu` |
| `BUILD_ARCH` | `x86_64`, `arm64`, `x86`, `armv7`, `ppc`, `wasm32` |
| `BUILD_TARGET` | the artifact or flavour: `sss-macos`, `sss-linux-x86_64`, `sss-windows-x86_64`, `sss-apk`, `sss-ios`, `web-jspi`, `web-asyncify`, `sss-switch` (RetroArch core), `sss-switch-native`, `sss-vita` (RetroArch core), `sss-vita-native`, `sss-wiiu`, `libretro`, `host` (a local build) |
| `BUILD_CC` | `qbooster-` and 12 characters of the QBooster checkout's commit, plus `-dirty` when a tracked file differs from it |

Decisions:

1. **Not secrets.** Unlike `DB_URL` and `DB_KEY` they go into every build, pull requests, previews and local builds included, and may be logged. The guarantees for the secret keys are unchanged: no line break in a value, no value printed.
2. **`scripts/build-platform.sh`** resolves the four values from `QBOOSTER_BUILD_TARGET` (default `host`: the machine's OS and architecture) and the table in its header. `QBOOSTER_BUILD_OS`, `QBOOSTER_BUILD_ARCH` and `QBOOSTER_BUILD_CC` replace a derived value; an unknown target, or an OS or architecture outside the sets above, is an error. `scripts/app-build-vars.sh --platform` calls it and the manifest names the results (`BUILD_OS=QBOOSTER_BUILD_OS` and so on); without `--platform` the script writes only what the environment holds, so a call with no variables still gives an empty file. `scripts/dev.sh` works `BUILD_CC` out on the host, where the checkout's git is, and passes the `QBOOSTER_BUILD_*` names into the container.
3. **One translation per artifact.** The values are embedded (`$EMBED`) in the generated C, so artifacts that shared one `sss.c` are translated separately: `scripts/sss-game.sh --translate-only` with its own `SSS_GAME_OUT` (the Switch native build; Android's x86_64 ABI, with `scripts/android-build.sh --abi-c ABI=FILE.c` choosing each ABI's C), and `scripts/web-build.sh --build-vars MANIFEST` for the two web modes. The data package of the web page holds the last mode's copy of the file; the game reads only the embedded one.
4. **Which build sets the target.** `macos-sss.sh` (`sss-macos`), `sss-playthrough.sh --ios` (`sss-ios`) and `--libretro`, `libretro-test.sh --sss` (`libretro`) set it themselves; `ci.yml` sets `QBOOSTER_BUILD_TARGET` on the Steam Deck job (`sss-linux-x86_64`) and on the SSS build steps of the Android, Switch, Vita and Wii U jobs; `sss-web.sh` passes the manifest to the web build. Every other build is `host`.
5. **The Linux and Steam Deck tarball is `BUILD_OS=linux`.** It is the only Linux artifact CI publishes, built in the Steam Runtime image, and the same file is the general desktop Linux download, so it reports `linux` and `BUILD_TARGET=sss-linux-x86_64` tells it from a host build; `steamdeck` is not a BUILD_OS value. No Windows, Vita native or Wii U native artifact is published; their targets are in the table for when one is.
6. **The oracles keep an empty file.** `scripts/sss-determinism.sh` does not call the script and keeps `assets/.env` empty. The qb64pe builds of `scripts/sss-game.sh` (`--qb64pe`, `--qb64pe-o2`) clear every `QBOOSTER_BUILD_*` and write the lines empty, so the oracle's builds do not claim QBooster's toolchain; the records blessed from them are unaffected. Nothing in the compared output (version and help text, render scenes, milestone logs, audio) contains these lines at the pinned SSS.
7. **`scripts/build-platform-test.sh`**, part of `make test`, checks the exact `assets/.env` for every target above, a local build, the unchanged secret behaviour, the refusals, and `BUILD_CC` for a clean, a modified and an untracked-file tree.
