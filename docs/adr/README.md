# Architecture Decision Records

One file per decision: what was found, what was decided, why, and what follows from it. Numbers are sequential and never reused; an ADR that records the decision of one issue is numbered 1000 + the issue number (ADR-1036 for #36). When a later decision replaces an earlier one, add a new ADR and mark the old one "Superseded by ADR-NNNN" in its Status line; do not rewrite history in the old file. Addenda that refine a decision without reversing it go at the end of that ADR under "Addendum: ...".

Start from [template.md](template.md).

| ADR | Decision |
|---|---|
| [0001](0001-transpile-to-c99-with-qb64pe-as-oracle.md) | Transpile to C99 with a transpiler written in C; qb64pe is the oracle; SSS is read-only |
| [0002](0002-reproduce-qb64pe-c-expression-types.md) | Generated expressions reproduce the C types of qb64pe's generated C++ |
| [0003](0003-sss-ratchet-and-pinned-ref.md) | SSS tests are gated by a ratchet list against a pinned SSS commit |
| [0004](0004-pending-cases-and-runtime-drivers.md) | Pending conformance cases are tested through temporary runtime C drivers until qbooster compiles them |
| [0005](0005-headless-audio-queue.md) | Headless audio: 48000 Hz, queue accumulates, real-time drain only on request |
| [0006](0006-runtime-errors-reenter-module-code.md) | ON ERROR re-enters the module-level code as qb64pe does; unhandled errors exit with a message instead of prompting |
| [0007](0007-builtin-tables-per-feature-group.md) | Builtin functions and statements are declared in per-group tables with optional hooks |
| [0008](0008-string-temporaries-and-by-reference-arguments.md) | String temporaries are freed to a per-function mark; arguments are passed by reference as qb64pe passes them |
| [0009](0009-files-and-environment-through-the-platform.md) | Files and the process environment are reached through platform.h |
| [0010](0010-differential-random-program-testing.md) | Seeded random programs are compared probe by probe against qb64pe and reduced in batches; findings become blessed cases |
| [0011](0011-arrays.md) | Arrays are runtime descriptors, allocated, checked and laid out as qb64pe's generated code does |
| [0012](0012-gosub-return-points-on-one-stack.md) | GOSUB return points live on one program-wide stack; RETURN dispatches over its own function's GOSUBs |
| [0013](0013-data-stream-fixed-strings-and-raw-sound-statements.md) | DATA is one byte stream built by the lexer; STRING * n is a char array; raw sound statements use the default queue |
| [0014](0014-unsigned-byte-and-offset-integers.md) | Unsigned, _BYTE and _OFFSET integers are C integer types with qb64pe's markup |
| [0015](0015-embed-paths-and-embedded-data.md) | $EMBED paths with `./` are source-relative, others working-directory-relative; embedded bytes are C arrays in the generated program |
| [0016](0016-compile-only-stubs-and-fail-fast.md) | Forms the headless runtime cannot reproduce fail fast with a message; forms with a headless answer are blessed |
| [0017](0017-types-and-static.md) | TYPEs are C structs with generated init, free and copy; STATIC locals use C static storage |
| [1015](1015-mem.md) | _MEM is a runtime struct over libqb's memory blocks and locks; fatal errors are blessed by their message |
| [1036](1036-x86-64-output-is-the-spec-and-requires-headers.md) | x86-64 qb64pe output is the spec on every platform; the runtime formats inf/NaN itself; `' requires:` marks only host-dependent cases; every CI job gates |
| [1041](1041-window-cases-under-xvfb.md) | Window cases (`' window`, a `$CONSOLE` program that opens a screen) are blessed under xvfb-run in the dev image and run headless through qbooster; `SCREEN handle`, `_DISPLAY` and `_AUTODISPLAY` follow libqb |
| [1042](1042-png-through-qb64pe-stb-codec.md) | `_LOADIMAGE` and `_SAVEIMAGE` use the stb_image and stb_image_write files qb64pe links, vendored unchanged; other formats fail fast |
| [1077](1077-array-extras.md) | REDIM _PRESERVE, implicit arrays, OPTION BASE and $DYNAMIC follow qb64pe's generated code, including `DIM a()` declaring a plain variable |
| [1083](1083-reproducible-container-toolchain.md) | A pinned Ubuntu 24.04 container image (`scripts/dev.sh`) is the reproducible build and test environment; CI's Linux jobs use it |
| [1084](1084-read-and-input-targets-and-fixed-strings-in-arrays-and-types.md) | READ and INPUT # take any target in qb64pe's store order; STRING * n is a char run in arrays and TYPEs |
| [1087](1087-on-goto-gosub-delay-and-return-label-on-an-empty-stack.md) | ON expr GOTO/GOSUB, _DELAY through the platform, RETURN label on an empty stack raises error 3 and keeps the stack empty |
| [1113](1113-changed-only-oracle-check-and-parallel-conformance.md) | The oracle check on a pull request re-checks only cases whose inputs changed (weekly: every case); each blessed case runs in a fresh directory; conformance cases run in parallel with fixed output order |
| [1129](1129-operand-evaluation-order.md) | Operands are evaluated in the order g++ gives qb64pe's C++, forced with temporaries |
