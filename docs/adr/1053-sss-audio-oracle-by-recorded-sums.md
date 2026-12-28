# ADR-1053: SSS's audio renderers are checked against SHA-256 sums recorded from the qb64pe builds, on x86-64 Linux only

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** #53, #39, ADR-0005, ADR-1036, ADR-1083, ADR-0003

## Context

SSS's audio is procedural (`_SNDRAW`). Two of its tools render it offline with no audio device: `tools/musrender.bas` (music cues to 22.05 kHz WAV) and `tools/voicerender.bas` (the speech synthesizer to 48 kHz WAV plus a `manifest.tsv`). Byte-identical output from the qbooster builds shows the synth arithmetic, the integer conversion of samples, `MKI$`/`MKL$`, `PUT #` to a BINARY file and the string handling around them all match qb64pe without anyone listening.

The renders are large (16 cues of 30 s are 1.4 MB each; 44 files in all) and come from SSS at the commit in `sss.ref`, so they cannot be conformance cases with expected text. The tools' `$EMBED` paths (`assets/...`) resolve, for qb64pe, against its install directory (SSS's `tools/buildqb` links `<install>/assets` to the checkout), so a qb64pe build changes the install.

The synth calls libm (`SIN`, `COS`, `EXP`, `SQR`: about 100 calls in `src/audio/snd.bas`, `music.bas` and `speech.bas`). ADR-1036 records that Apple's libm differs from glibc's in the last bit for some arguments.

First comparison (before any change): the qbooster builds matched the qb64pe 4.5.0 builds on all 44 files, both natively (Fedora, glibc 2.43) and in the dev container (Ubuntu 24.04, glibc 2.39); the qb64pe builds were made in the dev container.

## Decision

- `scripts/sss-audio-oracle.sh` builds both tools and makes a fixed set of renders: `musrender all 30`, two `musrender seq` lists, `musrender --mus assets/music/theme1.mus game 20`, and `voicerender --timings` over `conformance/sss-audio/voice-lines.txt` (kept in this repository, so the list does not move with SSS). Every written file and each run's standard output (output directory replaced by `OUT`) is listed as `sha256 size path`.
- `conformance/sss-audio/expected.txt` holds that listing for the qb64pe builds. Only `--bless` writes it, from qb64pe, run in the dev container (whose install is a private copy, so linking `assets` there touches nothing else); the script refuses an install whose `assets` entry points elsewhere. Its header names the qb64pe version and the SSS commit; a qbooster run fails when `sss.ref` pins another commit, so moving the pin needs a re-bless in the same change.
- The default mode (`make sss-audio-test`) builds with qbooster and compares; it runs in CI's `sss-tests` job, in the dev image, under the "All checks pass" gate. `--check` rebuilds with qb64pe and compares without writing; the `oracle` workflow runs it (`sss-audio-check`) when the script, `sss.ref` or `conformance/` change, weekly and on demand.
- The check runs on x86-64 Linux only, not in the portability jobs: per ADR-1036 the x86-64 output is the spec, and the renders go through the host libm, so an arm64 or macOS mismatch could come from libm rather than qbooster. ADR-1065 measured the other hosts: Linux arm64 matches, and the check also runs in its `portability` job; macOS arm64 and wasm32 differ by one LSB in a few samples of some music renders, which is accepted.

## Consequences

- A change to qbooster or the runtime that alters a sample, a header field or the tools' console output fails CI with the list of differing files; `build/sss-audio/qbooster/out/` keeps the renders for `cmp` against a local `--bless`/`--check` tree in `build/sss-audio/qb64pe/out/`.
- No conformance case was added for this decision: no difference was found to fix. A future difference becomes a blessed case for its root cause, as for any behaviour.
- Standard error is not compared (the qb64pe builds print ALSA messages there when there is no sound card).
- The CI step adds about 50 s to the `sss-tests` job locally (two tool builds, then about 15 s of rendering).

## Evidence

- `scripts/dev.sh scripts/sss-audio-oracle.sh --bless`: "blessed 44 files from QB64-PE Compiler V4.5.0, SSS f360ad901d9e48bf7ce9fff970c8e4d804f63f9a"; `--check` afterwards: "qb64pe builds match: 44 files".
- Re-bless for the pin a2c98a7ece2a915e5b71f0ac97e182c029b85830 (#482), in the container: "blessed 44 files from QB64-PE Compiler V4.5.0, SSS a2c98a7ece2a915e5b71f0ac97e182c029b85830"; only the header line changed, the recorded sums are the same.
- Re-bless for the pin b71bee6d18d5ea8ce7d068f8391f42c8cec454c7 (#490), in the container: "blessed 44 files from QB64-PE Compiler V4.5.0, SSS b71bee6d18d5ea8ce7d068f8391f42c8cec454c7"; only the header line changed, the recorded sums are the same.
- Re-bless for the pin 738a21ae85212c89018edaf403b57894fc546823 (#494), in the container: "blessed 44 files from QB64-PE Compiler V4.5.0, SSS 738a21ae85212c89018edaf403b57894fc546823"; only the header line changed, the recorded sums are the same.
- Re-bless for the pin ee7b60bdf34079ef4d1aaea135f153a6d81f6e25 (#496), in the container: "blessed 44 files from QB64-PE Compiler V4.5.0, SSS ee7b60bdf34079ef4d1aaea135f153a6d81f6e25"; only the header line changed, the recorded sums are the same.
- Re-bless for the pin c61dd4123519ae14be9739fc58099aa447d1dce7 (#524, camera unification (SSS #541) and telemetry flush (SSS #563)), in the container: "blessed 44 files from QB64-PE Compiler V4.5.0, SSS c61dd4123519ae14be9739fc58099aa447d1dce7"; only the header line changed, the recorded sums are the same.
- Re-bless for the pin 3588875674207e0417d4c73a7640b2afcb4648c7 (#772, story mode saves, HUD alerts, dishwasher and cantina scenes), in the container: "blessed 47 files from QB64-PE Compiler V4.5.0, SSS 3588875674207e0417d4c73a7640b2afcb4648c7"; 5 recorded lines changed besides the header line.
- `scripts/sss-audio-oracle.sh` natively and `scripts/dev.sh scripts/sss-audio-oracle.sh`: "qbooster builds match: 44 files"; `cmp` of each file of `build/sss-audio/qb64pe/out/` against `build/sss-audio/qbooster/out/`: 0 of 44 differ.
- SSS `tools/buildqb` (the `assets` link), `tools/musrender.bas` (`MR_Render`, `MR_WavHeader$`), `tools/voicerender.bas`.
