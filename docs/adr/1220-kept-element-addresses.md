# ADR-1220: A SUB or FUNCTION keeps the address of an array element it reads in several statements

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** #220, #210, #166, #259; ADR-0006, ADR-0011, ADR-0017, ADR-1060, ADR-1129, ADR-1210

## Context

SSS's `music_test` spends most of its time in the generated C of `MUS_MusicSample` (ADR-1210: 71 % of the samples gprof takes in the executable). That function reads `musVoice(musMSvi)` 65 times; every read was written as the descriptor cast, `qbrt_arr_check` of the subscript against the lower bound and count, and the element address, and every statement ends with `if (qbrt_new_error) qbrt_check(...)`.

`qbrt_arr_check` is inline (#166), so within one statement gcc already shares the loads. Across statements it cannot: `qbrt_check` is a call (it can run the ON ERROR handler, which can REDIM the array or change a SHARED subscript), so after every statement the descriptor and the subscript are loaded and checked again. Measured with a hand-edited copy of the generated C that computes `musVoice(musMSvi)`'s address once per voice: music_test 10.0 s of user time against 11.0 s (two runs each, pinned to one CPU, load 0.6 to 1.3), so the repeated checks are about a tenth of the test. Removing every statement's error check from the function instead made it no faster (11.2 s): the pending-error tests themselves are not the cost.

What the change must keep (qb64pe's generated C++ checks every subscript where it is read):

- error 9 at every statement that reads an element out of range, element 0 read, and a TYPE element stored to element 0 (`type_oob`);
- the first error of a statement wins, so another error raised before the subscript in qb64pe's order must stay the one reported (ERR 5 of `CVI("z")` before or after an element: `arr_kept_errors`);
- a plain array element store is skipped when its own subscript fails but not when the value's does (`a(q) = a(p) + 1`);
- a FUNCTION changing the subscript by reference or REDIMming the array in the middle of an expression, a SUB call, GOSUB, READ, ERASE, a store through a parameter that is another name of the subscript, and an ON ERROR handler that changes the subscript or the array before RESUME NEXT (`arr_kept_effects`);
- the order of operands (ADR-1129) and the float results (no reassociation, `-ffp-contract=off`).

## Decision

In a SUB or FUNCTION (not the module-level code, which the handler re-enters), the emitter (`compiler/src/emit.c`, "kept element addresses") keeps the address of an array element in a local `qbkpN` when:

- the element's array is not a `STRING` or `STRING * n` array and every subscript is an integer literal or a numeric variable that is not a parameter (a parameter can be another name of a variable stored to under its own name);
- two or more statements that read kept addresses read it (at most 64 elements per function).

Statements that read kept addresses: a numeric assignment to a variable or a TYPE element, the first condition of an IF, a DO or LOOP condition, a FOR's start, limit and step, a numeric SELECT CASE selector; and only when they are *pure*: they call no SUB or FUNCTION and no builtin but SIN, COS, TAN, ATN, ABS, SGN, INT, FIX and _PI, hold no string, `^`, `_ANDALSO` or `_ORELSE` (whose right operand may be skipped, ADR-1325), and so can raise no error but a subscript's error 9. An assignment to an array element keeps its own order (offset, pending-error test, value) and reads no kept address.

Bit N of the local `qbkv` says that `qbkpN` is current. Before such a statement, for each kept element it reads, `if (!(qbkv & bit)) { qbkpN = &element-with-its-checks; if (!qbrt_new_error) qbkv |= bit; }`; the statement then reads `(*qbkpN)`. Since the statement can raise nothing but error 9, computing its addresses first gives the same error at the same statement, and an out-of-range subscript leaves the bit clear, so the next statement checks again, as qb64pe does.

The bits are cleared, in the generated C, wherever an address can go stale:

- after a store to a variable used as a subscript (assignment, the FOR counter): that variable's elements; after a store through a parameter: all;
- before any statement that is not a pure assignment, IF, FOR, DO, SELECT CASE, label, GOTO or EXIT (SUB calls, PRINT, READ, ERASE, GOSUB, RETURN, ...), and after a DIM or REDIM that allocates;
- in a condition or a FOR or SELECT CASE expression that is not pure, before it is evaluated (each time, for a loop condition);
- before `qbrt_check` runs a pending error's handler: at each statement end, in the FOR error path, at a RETURN target, at the start of an ELSEIF block that handles an error left pending by its chain, with or without RESUME (retry) in the program (#282, `elseif_err_kept`, `elseif_err_kept_retry`), and in conditions through `qbrt_cond_kept` and `qbrt_cond_err_kept` (`runtime/core/qbrt.h`), which clear `*kept` before calling `qbrt_check`.

A function with no element read in two pure statements is emitted as before.

## Consequences

- music_test: see Results. `MUS_MusicSample` keeps one address (`musVoice(musMSvi)`); its harmonic loop reads the voice's wave without a check per harmonic.
- The generated C grows by one line per statement that reads a kept address (see Results).
- Arrays in conditions of ELSEIF and CASE, PRINT arguments, assignments to array elements and arguments of calls are not served from kept addresses; neither is the module-level code. Those are left as they are; a later change can extend the pure statements.
- Descriptor loads for elements with changing subscripts (`musInvK(musMSk)` in the same loop) are not kept.

## Results

Development host (i7-6700, 4 cores, 8 threads), native gcc 16.2.1, SSS at `sss.ref`, the qbooster of origin/main (before) against this change (after), the same runtime archive. The host was shared with other builds throughout: the 1-minute load average is given with each measurement.

music_test, user + system CPU seconds of the test binary run directly (`QBRT_AUDIO_DRAIN=never`, stdin from `/dev/null`), pinned to CPU 6 with `taskset`, before and after taking turns:

| sitting | load | before | after | after / before |
|---|---|---|---|---|
| 5 runs each, median (min to max) | 19.7 to 23.7 | 20.08 (18.44 to 20.34) | 17.20 (15.90 to 17.38) | 0.86 |
| 3 runs each, median, user time only | 16.2 to 22.4 | 20.09 | 16.97 | 0.84 |

In `make sss-test JOBS=4` (load about 17) music_test took 17.1 s of CPU against its limit of 40 s (ADR-1210).

SSS's frame bench (`tests/bench/bench.txt` and `level1.txt`, the qbooster builds only, SSS's own `--bench` counters, pinned to CPUs 4-7, 5 runs each, taking turns), median (min to max) of the `total` ms per frame: `bench` 2.24 (1.31 to 3.87) before, 2.68 (0.99 to 3.20) after; `level1` 1.15 (0.80 to 2.00) before, 0.85 (0.79 to 1.93) after, at load 19 to 31. The spread within each build is larger than the difference between them, so this sitting shows no change in frame time either way; of SSS's 1700-odd generated functions, 71 keep an address.

Generated C: music_test 940818 to 965924 bytes (+2.7 %); the game (`sss.bas`) 16015967 to 16144347 bytes (+0.8 %). Compiling music_test's C took 17.2 s of user time after against 16.6 s before (one run each, under the same load).

## Evidence

- `conformance/arr_kept_errors.bas`, `conformance/arr_kept_effects.bas`, `conformance/elseif_err_kept.bas`, `conformance/elseif_err_kept_retry.bas` (blessed from qb64pe 4.5.0); with the clears removed from the emitter (each kind separately: statement clears, the handler's clear at a statement end, the clear in `qbrt_cond_err_kept`) `arr_kept_effects` fails, so the case covers each.
- `make test`, `make rt-test`, `make sss-test`, `make sss-audio-test` (44 WAVs byte-identical).
- The generated C of `tests/music_test.bas` (`build/qbooster tests/music_test.bas` from the SSS root).
