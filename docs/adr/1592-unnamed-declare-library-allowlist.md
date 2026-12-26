# ADR-1592: An unnamed DECLARE LIBRARY block is accepted only for a fixed allowlist

- **Status:** Accepted
- **Date:** 2026-12-25
- **Related:** #592, #551, #317; ADR-1317 (amended), ADR-1048, ADR-1343

## Context

ADR-1317 rejects every `DECLARE LIBRARY` without a library name: `DECLARE LIBRARY without a library name is not supported: native library bindings are excluded (ADR-1317)`. It also says the form may be revisited for a library every target can provide.

QB64-PE 4.5.0's own source has three unnamed blocks (#592; found by the #551 oracle probe, which translates `qb64pe.bas` with qbooster):

| Where | Declaration | Use |
|---|---|---|
| `source/qb64pe.bas:268` | `FUNCTION getpid& ()` | `thisinstancepid = getpid&` at start-up on every run (names the temp folder) |
| `source/ide/ide_methods.bas:6964` | `SUB set_foreground_window (BYVAL hwnd AS _OFFSET)` | the Windows debugger path |
| `source/ide/ide_methods.bas:15157` | `FUNCTION logical_drives& ()` | the Windows drive list |

Without the form the translated compiler cannot be built from unmodified sources, and with the blocks commented out and `getpid&` replaced by a constant its `-z` output differs from qb64pe's in `tempfoldersearch.bin`, a 4-byte process id.

An unnamed block names no header: the C functions it declares are ones qb64pe's runtime already links. The three above are libqb's: `getpid` is the C library's; `set_foreground_window` is `libqb.cpp`'s, which calls `SetForegroundWindow` under `QB64_WINDOWS` and does nothing otherwise; `logical_drives` is `qbx.cpp`'s, which returns `GetLogicalDrives()` under `QB64_WINDOWS` and 0 otherwise (qb64pe 4.5.0 in the dev container).

Options considered in #592: a runtime shim for `getpid` behind `runtime/platform.h`; an intrinsic for the process id with the oracle source edited; keeping the exclusion and the source edit. The decision recorded on #592 is an allowlist.

## Decision

- An unnamed `DECLARE LIBRARY` block is accepted when every declaration in it is on a fixed allowlist, kept in `compiler/src/libshim.c`, with the signature `qb64pe.bas` writes for it:

  | Declaration | Becomes |
  |---|---|
  | `FUNCTION getpid& ()` (LONG result, no parameters) | `qbrt_lib_getpid`, which returns `qbrt_plat_getpid()` |
  | `SUB set_foreground_window (BYVAL hwnd AS _OFFSET)` | `qbrt_lib_set_foreground_window`, which does nothing |
  | `FUNCTION logical_drives& ()` (LONG result, no parameters) | `qbrt_lib_logical_drives`, which returns 0 |

  `ALIAS` works as in a named block (the C name is matched exactly, and with no `ALIAS` the BASIC name is matched without regard to case). A block may hold any of them.
- Anything else keeps ADR-1317's rejection and message:
  - a block none of whose declarations is on the list (an empty block included): `DECLARE LIBRARY without a library name is not supported: native library bindings are excluded (ADR-1317)`, at the `DECLARE` line;
  - a block with at least one allowed declaration and one that is not: `DECLARE LIBRARY without a library name: FUNCTION NAME is not allowed; only getpid, set_foreground_window and logical_drives are (ADR-1592)`, at the first declaration not on the list;
  - an allowed name with other parameters or another result type: `DECLARE LIBRARY without a library name: FUNCTION GETPID does not match the parameters of the runtime's getpid`, at that declaration.
- `qbrt_plat_getpid(void)` is added to `runtime/platform.h` (section 8, the process environment) and implemented in the headless backend, which the other backends share: `getpid()` on POSIX hosts (Linux, macOS, Android, iOS), `GetCurrentProcessId()` on Windows, and the fixed value 1 on targets with no processes of their own: the browser (Emscripten), the Switch, the PS Vita and the Wii U. `runtime/core`, `gfx`, `snd` and `math` include no OS header for it: `runtime/lib/qbrt_lib.c` calls the platform function.
- `set_foreground_window` and `logical_drives` are IDE-only Windows calls, kept so that `ide_methods.bas` translates. On every target they behave as qb64pe's Linux build does (ADR-1343): the first does nothing, the second returns 0. A Windows build of qbooster does the same until #365 makes it follow qb64pe on Windows.
- Amendment (#635): a `DECLARE LIBRARY` block, named or not, may stand inside a SUB or FUNCTION, at any block depth, as `ide_methods.bas` writes the two Windows-only ones (`SUB DebugMode` at line 6964 and the drive-listing function at line 15157). The same rules apply (an unnamed block holds only the allowlist, a named one a library with a shim). Its names are global, as qb64pe's: callable above the block, from module level and from every other procedure, wherever the block sits (qb64pe reads the block before it compiles any procedure body). A name declared twice, in two blocks or in a block and a procedure, is an error in qb64pe (`Name already in use`) and in qbooster (`NAME is already defined`).
- Every other native binding stays excluded (`DECLARE DYNAMIC`, `CUSTOMTYPE` and `STATIC LIBRARY`, a named library without a shim). A later allowlist entry needs a change to this ADR's table, a shim and a conformance case.

## Consequences

- The first error of the #551 probe on unmodified `qb64pe.bas` is gone; `tempfoldersearch.bin` in `-z` output holds the process id again.
- The process id is a program-visible value that differs between runs, so cases print only `getpid& > 0` and equalities.

## Evidence

- `conformance/declare_library_unnamed` (getpid, with and without `ALIAS`) and `declare_library_unnamed_noop` (the two no-ops, in blocks of their own and mixed with `getpid`), blessed with `scripts/dev.sh scripts/bless.sh` from qb64pe 4.5.0: qb64pe compiles and runs all three forms on Linux.
- `conformance/errors/declare_library_noname` (now `getuid`, not on the list), `declare_library_unnamed_mixed`, `declare_library_unnamed_mixed_first`, `declare_library_unnamed_signature` and `declare_library_unnamed_signature_byval`.
- `conformance/declare_library_in_proc` (unnamed blocks in a SUB, in an IF in a FUNCTION, with `ALIAS`; called from module level above them and from other procedures), `declare_library_in_proc_named` (a named block in a SUB), `errors/declare_library_in_proc_noname`, `_mixed`, `_dynamic` and `_dup`; qb64pe 4.5.0 compiles and runs the two cases and refuses the duplicate.
- `source/qb64pe.bas:268`, `source/ide/ide_methods.bas:6964` and `:15157`, `internal/c/libqb.cpp` (`set_foreground_window`), `internal/c/qbx.cpp` (`logical_drives`) in the qb64pe 4.5.0 install.
