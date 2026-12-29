# ADR-1036: x86-64 qb64pe output is the spec; the runtime formats deterministically; `' requires:` marks host-dependent cases

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** #36, #65, Super-Spaceguy-Shooter#529, ADR-0001, ADR-0002

## Context

Expected output is blessed from qb64pe 4.5.0 on Linux x86-64 (glibc). The `portability` CI jobs build and test qbooster on macOS arm64 (`macos-latest`) and Linux arm64 (`ubuntu-24.04-arm`). Until this decision they were `continue-on-error`, so every run showed a red job and the failures were not acted on. The logs of run 49661184632 (main at the merge of #94) show four distinct causes:

1. **NaN text from the host printf.** `_ASIN(2)` printed `nan` on macOS where qb64pe prints ` nan`: the formatter (a port of libqb's `qbs_str`, ADR-0002) passed NaN to the host `printf`, and macOS's drops the space flag for NaN. glibc on arm64 matched.
2. **libm results in the last bit.** `ATN(2)` (DOUBLE, plain `atan()` in the generated C) and `_ASIN(0.5)` (`asin()`) printed `1.107148717794091` and `.5235987755982988` on macOS against qb64pe's `1.10714871779409` and `.523598775598299`. The generated C for these calls double functions, not `long double` ones, so the difference is Apple's libm against glibc's; glibc on arm64 matched.
3. **The sign of the NaN an invalid operation gives.** `MKD$(v - v)` with `v` infinite ends in `248 255` on x86-64 (SSE's default NaN has the sign bit set) and `248 127` on arm64 (positive default NaN), on both arm64 hosts. This is the CPU executing the generated subtraction. libm's NaNs are a different matter: `_ASIN(2)` is a positive NaN on x86-64 and arm64 alike, so a runtime rule that flips NaN signs on arm64 would fix one and break the other.
4. **80-bit `_FLOAT`.** `_MK$(_FLOAT, x)` writes the 10-byte x87 value (ADR-0002, `mk_typed`); `long double` is IEEE binary128 on Linux arm64 and the same type as `double` on macOS arm64, so the bytes differ, and `_CV(_FLOAT, _MK$(_FLOAT, 0.1)) = 0.1##` is false on x86-64 only because the x87 mantissa has 64 bits.

## Decision

- **qb64pe's output on Linux x86-64 is the spec**, on every platform qbooster builds for.
- **What the runtime formats does not depend on the host.** The number formatter writes `inf`/`nan` text itself, exactly as glibc on x86-64 writes it for the same conversion (sign or space, case from the conversion, the terminating NUL that the shared-buffer quirk then reads); finite values still go through `snprintf`, whose finite output matched on glibc x86-64, glibc arm64 and macOS in CI. Any future runtime text that varies by host is fixed the same way.
- **`' requires: NAME` covers only behaviour that comes from the host, not from qbooster**: the CPU's arithmetic (`x86-default-nan`), the `long double` type (`x87-long-double`), the C library's math functions (`glibc-libm`), the timing of the host's sleep (`fine-sleep`, ADR-1209), and a host shell for `SHELL` (`shell`; absent on wasm32, where the target gives the no-shell result of ADR-1343, #396). The header sits in the first five lines of a case. `scripts/probe-platform.c`, compiled with the project flags, prints the properties a host has; `scripts/conformance.sh` prints `skip NAME (requires ...)` for a case whose properties are missing. On an x86-64 host such a case fails instead, so the x86-64 jobs always run every case.
- **Cases are split so that only the host-dependent lines are in `requires` cases**; everything else runs everywhere. A `requires` case is blessed from qb64pe like any other. Current ones: `math_libm` and `math_extra_libm` (glibc-libm), `mk_nan` (x86-default-nan), `math_extra_nan` (x86-default-nan and glibc-libm), `mk_float` and `cv_float` (x87-long-double), `limit_rate` and `win_limit_display` (fine-sleep: the host's sleep timing, ADR-1209), `shell_stmt` (shell).
- **Every CI job gates.** No job is `continue-on-error`; the `gate` job ("All checks pass", `scripts/ci-gate.sh`) needs every job of `ci.yml`, as Super-Spaceguy-Shooter's gate does. `scripts/merge-pr.sh` waits for every check on the head, required or not.

## Consequences

- The portability jobs test qbooster itself on arm64; a new divergence there fails CI and is either fixed in the runtime or, if it is one of the host properties above, moved into a `requires` case. A new property name needs a line in `scripts/probe-platform.c` and in this ADR.
- `requires` is not a way to accept a qbooster bug on another platform. Emulating 80-bit `_FLOAT` and shipping deterministic libm functions are out of scope here; both belong to #65 (cross-target float determinism, which decides whether `runtime/math/` replaces the host libm) and follow SSS#529's finding that SSS should not depend on qb64pe's 80-bit intermediates. #65 decided to keep the host libm and the host `long double` (ADR-1065), so the `glibc-libm` and `x87-long-double` cases stay `requires` cases.
- `ABS`, negation and other operations on a NaN keep the host's sign; only cases that observe that sign are marked.
- Making `gate` a required check is a repository-settings decision, separate from this ADR.
- Windows x86-64 (ADR-1344) added the property `posix-paths` (absolute paths from `/`, executables without a suffix), held by every host but Windows and the Vita (ADR-1430): `cwd_root` and `environ_posix` carry it. Windows also lacks `glibc-libm`, `fine-sleep`, `shell` (its `system()` uses cmd.exe) and `posix-files` (paths start at a drive), so the rule that an x86-64 host runs every case applies to Linux x86-64, the reference.
- `rename-slash` is held by every host but macOS, Windows and the Vita: which error `rename()` gives for a file with a slash after its new name, or after its old name when the new one's folder is missing, comes from the operating system. `name_slash_order` carries it; `name_slash` has the lines that are the same on macOS.
- wasm32 (`make TARGET=wasm`, ADR-1064) has none of the three properties, and the suite skips their `requires` cases there.
  - Its `long double` is binary128 in software.
  - Its libm is musl, where `_ASIN(2)` is a negative NaN. That line therefore moved from `math_funcs` to `math_libm`; the "positive on x86-64 and arm64 alike" of cause 3 holds for glibc only.
  - The WebAssembly specification leaves the sign of an invalid operation's NaN open.

## Evidence

- CI run 49661184632 (portability logs for both arm64 hosts); the PR for #36 shows the jobs green.
- Generated C of `conformance/math_funcs.bas`: `atan(V_D_D)`, `asin(0.5)` (double libm).
- `conformance/math_funcs`, `math_libm`, `mk_layout`, `mk_nan`, `mk_typed`, `mk_float`, `cv_typed`, `cv_float`, `special_values`, `pow_inf_print`.
- `runtime/core/qbrt_numfmt.c` (`fmt_num`), `scripts/probe-platform.c`, `scripts/conformance.sh`, `scripts/ci-gate.sh`, `scripts/merge-pr.sh`.

## Addendum: one filtered job (ADR-1307, #452)

Every job still gates. The one exception to "every needed job succeeded" is `ios` on a pull request that changes none of its paths: the gate passes it as skipped only when the `changes` job, which is gated too, said it need not run (`scripts/ci-gate.sh --filtered`). The portability jobs now run on Linux arm64 only; macOS's headless suite runs in the job `macos` (ADR-1803).
