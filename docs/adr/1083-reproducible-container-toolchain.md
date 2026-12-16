# ADR-1083: A pinned Ubuntu 24.04 container image is the reproducible build and test environment

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issue #83, ADR-0001, ADR-0003, ADR-0010; #36, #38, #41, #54, #59; SSS #529

## Context

Expected output comes from qb64pe (ADR-0001), and qb64pe's floating-point output depends on the C library's libm: transcendental functions, `powl` and `long double` formatting (SSS #529, #36). Results made on different hosts can therefore differ even with the same qb64pe version and the same source.

How the environments compare:

| Environment | Distribution | glibc | Compiler |
|---|---|---|---|
| Development host | Fedora | 2.43 | gcc 16 |
| CI runners | Ubuntu 24.04 | 2.39 | gcc 13 |

- CI's `oracle.yml` re-runs `scripts/bless.sh --check` on Ubuntu 24.04, and it passes.
- SSS blesses its golden images in its own dev image (`tools/container/Containerfile` in SSS): `ubuntu:24.04`, by tag, with qb64pe v4.5.0, mirroring its CI.
- Later milestones need more host tools: Xvfb for windowed cases (#41), SDL2 (#54) and libcurl (#59) development headers. None of them is installed on the development host.
- Several agents and people work in parallel. qb64pe compiles inside its install directory, and the install is only safe to share under a lock (`scripts/with-qb64pe-lock.sh`).

A digest-pinned base image alone does not fix libm. The Ubuntu 24.04 image of 2026-11-20 ships `libc6 2.39-0ubuntu8.12`. Installing `build-essential` pulls in `libc6-dev`, which requires the exact `libc6` version, so libc6 moves to whatever the archive holds on the day of the build (`8.13` when this was written).

Installing everything from `snapshot.ubuntu.com` at a fixed timestamp would pin every package. It was tried and rejected: the snapshot served about 25 KB/s against about 300 KB/s from the archive for the same `.deb` on the development host, and the image needs about 190 MB of packages. (Superseded: see the addendum on the apt snapshot, #305.)

## Decision

1. **One image definition, `tools/container/Containerfile`, is the reproducible environment.**
   - It is based on `docker.io/library/ubuntu:24.04`, pinned by index digest.
   - The packages that decide floating-point results are installed at exact versions listed in `tools/container/pinned-packages.txt`: `libc6` and `libc6-dev` (libm), `gcc-13` and `g++-13` (qbooster, the runtime and qb64pe's generated C++), `libgcc-s1` and `libstdc++6`.
     - Once the archive stops offering a listed version, the image build fails. It does not silently drift.
     - An image already built (locally or in CI's cache) keeps working.
     - Other packages come from the archive as of the build. None of them is in the path of program output. (Since #305 all packages come from a fixed snapshot: see the addendum.)
   - It holds:
     - the C toolchain (`build-essential`, the gcc CI uses);
     - qb64pe v4.5.0 in `/opt/qb64pe`, installed by `scripts/install-qb64pe.sh` through a thin wrapper (`tools/container/install-qb64pe-image.sh`: non-root user, move, permissions, one warm-up compile);
     - Xvfb, `libsdl2-dev`, `libcurl4-openssl-dev` and `pkg-config`;
     - git, gh, jq, curl.
   - Changing the digest, a pinned version or the qb64pe version is a deliberate change. It is made together with `scripts/bless.sh --check` and `--check --pending` runs in the new image.
2. **SSS's dev image is matched, not reused.**
   - Shared with it: distribution, release and qb64pe version.
   - Not shared: the image itself. SSS's image is not published, its base tag floats, and it carries SSS-only tools (PulseAudio, ffmpeg, Mesa drivers, SSS warm-up programs).
3. **`scripts/dev.sh CMD...` is the only entry point.**
   - Image tag: `localhost/qbooster-dev:<hash>`, where the hash covers every file the build reads. The image is built only when that tag is missing. The build context is a temporary directory holding only those files.
   - Mounts and working directory: the worktree is mounted at its own path, plus the git common directory for linked worktrees, with `:z` for SELinux. The command runs in the caller's directory.
   - User: the caller's uid (podman `--userns=keep-id`; rootful docker `--user`).
   - Isolation: no network unless `QBOOSTER_DEV_NET=1`, stdin from `/dev/null` unless `QBOOSTER_DEV_STDIN=keep`, no `DISPLAY`, and a wall-clock limit (`QBOOSTER_DEV_TIMEOUT`, default 3600 s).
   - Engine: podman if present, otherwise docker (`QBOOSTER_ENGINE` overrides).
   - Every Makefile target and script runs in it unchanged.
4. **The native build stays first-class.** The toolchain still needs only a C compiler (ADR-0001). The container is the reproducible path, not a requirement.
   - `build/` is shared by both paths. The Makefile records the compiler's identity in `build/cc-id`, and every object depends on it, so switching between native and container builds rebuilds rather than mixing objects from two compilers.
5. **qb64pe concurrency in containers.**
   - Each container's `/opt/qb64pe` is its own copy-on-write layer, so compiles in different containers never share an install directory.
   - `XDG_RUNTIME_DIR` is unset in the container, so the install lock (`with-qb64pe-lock.sh`) is a file in the container's own `/tmp`. It serialises compiles within that container, which is the only place they can collide on that install.
   - It never waits for, or excludes, the host's lock or another container's. Neither of those can touch the container's install.
6. **CI runs its Linux jobs in the image.**
   - Covered: `ci.yml`'s `build-test` and `sss-tests`, and `oracle.yml`'s `bless-check`.
   - Each builds the image from the same definition through `.github/actions/dev-image`. That action caches a `docker save` archive with `actions/cache`, keyed on the image tag. Images are never pushed to a registry.
   - CI uses docker, the host uses podman, so both engine paths are exercised.
   - The portability jobs (macOS arm64, Linux arm64) stay native: they test qbooster on other hosts against this reference, and gate like every other job (ADR-1036).
7. **Later toolchains are separate stages.** Emscripten and node (M5) and the Android and iOS SDKs are not in the default image.
   - They are added as stages built `FROM dev` in the same Containerfile, selected with `QBOOSTER_DEV_TARGET=<stage>`, which also suffixes the image tag.
   - The default target is the `dev` stage, so the default image does not grow with them.
   - The first is `emscripten` (#64, ADR-1064). `tools/container/install-emscripten-image.sh` installs Emscripten 7.0.5 and node 26.15.0, each pinned by version and SHA-256, warms Emscripten's cache for the project's flags and freezes it. CI's `wasm` job runs in it.

## Consequences

- Results from developers, agents and CI come from one libm and one compiler. A host-only difference (Fedora's glibc 2.43 against 2.39) shows up as a native-only failure in a known environment, not as an unexplained one.
- If `bless.sh --check` ever reports a difference in the image, that is a question of which environment is the oracle, and needs a person's decision. Expected files are never re-blessed just to make one environment match.
- The first image build downloads about 190 MB of packages and compiles qb64pe; the image is about 915 MB. On the development host that took 22 minutes, almost all of it download time. Later runs start in about a second. CI pays the build only when an input changes.
- `fetch-sss.sh` needs the network: run it natively or with `QBOOSTER_DEV_NET=1`. `make sss-test` itself runs offline once `build/sss` is present. CI runs it natively through `.github/actions/sss`, from a cache keyed by `sss.ref` (ADR-0003, addendum #314).
- Windowed qb64pe programs (#41) can use `xvfb-run` inside the image; no host install is needed.
- An Ubuntu update to a pinned package makes a fresh image build fail until someone bumps `pinned-packages.txt` and re-checks the oracle. This is deliberate: a libm change is visible, not silent.

## Evidence

Measured on the development host (podman 5.8.9, rootless, SELinux enforcing), image `localhost/qbooster-dev`. The image reports `ldd (Ubuntu GLIBC 2.39-0ubuntu8.13) 2.39`, `cc (Ubuntu 13.3.0-6ubuntu2~24.04.2) 13.3.0` and `QB64-PE Compiler V4.5.0`.

Current results, on the merge train that brings this ADR to main (main at the merge of #144, plus #143, #140, #145 and #148):

- **Oracle checks:**
  - `scripts/dev.sh scripts/bless.sh --check --all`: 236 of 236 `same`, no differences.
  - `scripts/dev.sh scripts/bless.sh --check --pending --all`: 2 of 2 `same`.
- **Test suites:**
  - `scripts/dev.sh make test`: 345 passed, 0 failed, 0 skipped.
  - `scripts/dev.sh make rt-test`: 1 passed, 0 failed.
  - `scripts/dev.sh make sss-test`: 67 pass, 0 run-fail, which is the ratchet. `music_test` took 15.4 s and 16.7 s against the 20 s limit, on a loaded host.
- **Native build:** the same `make test` (345 passed, with the same results at `QBOOSTER_JOBS=1` and `8`) and `make rt-test` passed natively. The Makefile rebuilt every object for the host compiler.
- **Timing-dependent case:** `conformance/snd_raw_drain` (#104, made timing-independent in #109) gave `same` in 9 container runs, 12 native runs, and 4 runs of a container check concurrent with a native check.
- **Concurrency:** containers started at the same time from different worktrees never interfered with each other's compiles. Two checks of one worktree at the same time share `build/bless-check/` and can overwrite each other's output. Run concurrent checks from separate worktrees.

The first measurements, with 39 cases and 51 pending ones, are in issue #83.

## Addendum: apt reads a fixed Ubuntu snapshot (#305)

- **Date:** 2026-12-16

### Context

Every package not listed in `pinned-packages.txt` came from the live archive. A fresh image build was therefore neither reproducible nor safe from the archive moving underneath it. PR #302's first CI attempt (ci run 49853725121, oracle run 49853725258) missed the image cache and failed in all 7 jobs that had to build it:

- six jobs: `404 Not Found` for `python3.12 3.12.3-1ubuntu0.19` packages that the index listed but `security.ubuntu.com`'s pool no longer held;
- one job: `File has unexpected size (1915025 != 1915045). Mirror sync in progress?` for `noble-updates/main/binary-amd64/Packages.gz`.

The snapshot service was rejected above for speed. Measured again on the development host for the same 10.7 MB `.deb`: 1.57 MB/s from `snapshot.ubuntu.com`, 0.88 MB/s from `security.ubuntu.com`, 0.17 MB/s from `archive.ubuntu.com`.

### Decision

- The timestamp is one `ARG`, `UBUNTU_SNAPSHOT` (now `20261215T000000Z`), in `tools/container/Containerfile`. Before its first `apt-get`, the `dev` stage:
  - rewrites the `URIs:` of the base image's `/etc/apt/sources.list.d/ubuntu.sources` (`archive.ubuntu.com` and `security.ubuntu.com`) to `https://snapshot.ubuntu.com/ubuntu/<UBUNTU_SNAPSHOT>/`, an immutable view of every suite at that moment;
  - fails the build if any source in `/etc/apt` still names another URI, so a changed base image cannot fall back to the live archive unnoticed;
  - writes `/etc/apt/apt.conf.d/50qbooster` with `Acquire::Retries "5"` (a failed download is tried up to five more times, for network errors) and `APT::Update::Error-Mode "any"` (without it, an index that fails to download is only a warning and `apt-get update` succeeds with stale or missing lists).
- apt's own `APT::Snapshot` setting was tried first and is not used. With it, CI's first build (ci run 49860398028, job `build-test`) still fetched `noble-security/universe/binary-amd64/Packages.gz` from `security.ubuntu.com`, whose Release was dated 2026-12-16 15:19, and failed on the same `Mirror sync in progress?` error. Rewritten sources leave apt no live-archive host to use.
- The sources and settings stay in the image, so every stage built `FROM dev` (the `emscripten` stage, later SDK stages) reads the same snapshot with no change of its own.
- The snapshot is served only over https, and the base image has no CA certificates. The first `apt-get update` and the install of `ca-certificates` alone run with `Acquire::https::snapshot.ubuntu.com::Verify-Peer=false`. Integrity does not depend on TLS: apt still checks the `InRelease` signature against the base image's Ubuntu keyring and every file against the hashes it lists, which is all that protected the plain-http archive used before. Everything after that runs with TLS verified.
- `pinned-packages.txt` stays. The snapshot fixes its versions already; the list makes the floating-point toolchain explicit and fails the build if a bump of the snapshot moves one of them.

### Bumping the snapshot

1. Pick a timestamp (`YYYYMMDDTHHMMSSZ`, UTC) and check that its indexes hold every version in `pinned-packages.txt`, for example from `https://snapshot.ubuntu.com/ubuntu/<timestamp>/dists/noble-updates/main/binary-amd64/Packages.gz` and `noble-security`. Bump `pinned-packages.txt` too if libc6 or the compilers moved on purpose.
2. Change `UBUNTU_SNAPSHOT` in `tools/container/Containerfile`. That changes the image tag, so every CI job rebuilds the image once.
3. Rebuild with `scripts/dev.sh --build` and run `scripts/dev.sh make test` and `scripts/bless.sh --check --all` and `--check --pending --all` in the new image, as for any other bump in this ADR.

### Consequences

- A fresh image build installs the same package versions on every host and every day, until the timestamp is changed.
- Mirror-sync races cannot occur: snapshot content never changes once published.
- The build depends on `snapshot.ubuntu.com` being reachable. A network blip is retried; an outage of the service fails the build, which is visible rather than silent.
- The consequence above that an Ubuntu update to a pinned package makes a fresh image build fail no longer holds: updates reach the image only through a bump.

### Evidence

On the development host (podman 5.8.9), image `localhost/qbooster-dev:30e6d37bf480fbab`:

- The `dev` stage built from nothing in 6 min 26 s with `archive.ubuntu.com` and `security.ubuntu.com` resolved to an unreachable address (`podman build --add-host`), so no file came from the live archive. The image's sources name only `https://snapshot.ubuntu.com/ubuntu/20261215T000000Z/`.
- The image reports `ldd (Ubuntu GLIBC 2.39-0ubuntu8.13) 2.39` and `cc (Ubuntu 13.3.0-6ubuntu2~24.04.2) 13.3.0`, the same as before the change.
- `scripts/dev.sh make`: no warnings. `scripts/dev.sh make test`: 636 passed, 0 failed, 0 skipped.

## Addendum: CI jobs side by side and the compile cache (ADR-1307)

CI's long Linux jobs are split into parallel jobs that run the same commands, and the C compiles of SSS's game and console tests go through `scripts/cc-cached.sh`. Its cache is kept between runs under the ID of the loaded dev image, so an object is only ever restored into the toolchain that compiled it; `scripts/dev.sh` passes `QBOOSTER_CC_CACHE` into the container.
