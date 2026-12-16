# ADR-1223: A host-driven wait for a console line yields until the platform reports a line, and never blocks

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** #223, #63, ADR-1062

## Context

ADR-1062 made the END prompt yield to the host with `wait_ns = QBRT_WAIT_INPUT` and then read its line with the blocking `qbrt_plat_console_read_line`. A host that owns its loop (the browser, libretro) steps the program from its own frame callback and cannot have a step block until the person types a line. `platform.h` had no way to ask whether a line is there.

When this was decided, the END prompt (and falling off the end of a `$CONSOLE:ONLY` program) was the only console read: console `INPUT`, `LINE INPUT` and keyboard `INPUT$` are refused by qbooster ("not supported yet": `errors/input_keyboard`, `errors/line_input_keyboard`, `errors/input_dollar_keyboard`), and `INKEY$` reads the key buffer fed by platform key events, not the console stream. Console `INPUT` and `LINE INPUT` take the same wait when they are implemented (ADR-1062, implementation item 7).

What qb64pe 4.5.0 does with a console-only program's piped stdin, from runs of small probes: `LINE INPUT "p"; a$` and `INPUT "q", b, c$` print their prompts and read lines from stdin, without echoing them; `INPUT$(2)` did not return within 5 s with `ab` and a newline in the pipe; `INKEY$` polled for one second saw none of the piped bytes. At the end of input its `LINE INPUT` did not return either. So `INKEY$` and `INPUT$` are not console line reads, and the console `INPUT` statements are.

The headless backend read the line with `fgets` on `stdin`. Whether `stdio` holds a whole line cannot be asked without blocking, so the backend now reads file descriptor 0 itself.

## Decision

1. `platform.h` gains `int qbrt_plat_console_line_ready(uint64_t wait_ns)`: 1 when `qbrt_plat_console_read_line` would return without blocking (a whole line, the end of input or a read error is there), else 0, waiting at most about `wait_ns` for that; 0 does not wait. It flushes program output first, so a prompt shows while the host waits. `qbrt_plat_console_read_line` keeps its meaning (blocks until a line, `cap - 1` bytes or the end of input; returns -1 at the end).
2. `qbrt_wait_input` (the END prompt, and later console `INPUT`) in host-driven mode: yield a wait with `QBRT_WAIT_INPUT`; when stepped again, ask `qbrt_plat_console_line_ready`; if no line is there, yield the same wait again. The read that follows never blocks. The poll budget counts from the end of the wait, as for a timed wait. Straight through nothing changes: the read blocks.
3. The check's own wait depends on the host. A host that calls `qbrt_host_start` itself gets 0: a step never blocks. The desktop host loop (`qbrt_host_main`, `QBRT_EXEC=host`), which steps again at once, lets each check wait up to one poll budget, so a program waiting at a terminal returns to the host about once per host frame instead of spinning; with the zero budget of the stress setting it yields at every check. This is internal to `qbrt_host.c`; the host entry does not change.
4. The headless backend (and the SDL2 backend, which uses its console code) reads descriptor 0 with `read()` into a 4096-byte buffer of its own, after `select()` with the wait as timeout. A line is ready when the buffer holds a newline, is full, or the end of input or a read error (a closed descriptor) has been seen.
5. The libretro backend has no console input (ADR-1069, item 8): its line read gives the end of input at once, so its `qbrt_plat_console_line_ready` is always 1 and never touches the frontend's descriptor 0. `layer.h` renames the headless check like the headless read.

## Consequences

- Program-visible behaviour does not change: the END prompt consumes the same line (up to 255 bytes, as `fgets` with the same buffer did) and every conformance case gives the same bytes in both modes. A line longer than 255 bytes is now waited for in full before the prompt returns, where `fgets` returned after 255 bytes; the prompt discards the line either way.
- In host-driven mode a program waiting for console input yields `QBRT_STEP_WAIT` with `QBRT_WAIT_INPUT` once per step until the line is there; a host sees as many of those steps as it makes while waiting.
- A backend that cannot block (the browser) answers from what it already holds and ignores `wait_ns`.
- Nothing else reads `stdin` through `stdio`; a later reader of console input must go through these two calls, or the backend's buffer and `stdio`'s would split the stream.

## Evidence

- `runtime/tests/host/` handshake cases (`scripts/host-test.sh`, run by `make test` and under ThreadSanitizer and AddressSanitizer with UBSan in CI's `host-driven` job), with `host_driver.c` giving the program a pipe as stdin (`--pipe`, `--feed N TEXT`, `--close N`): `input_ready` (lines already there: one wait), `input_late` (two waits on an empty pipe and two on part of a line, then the line), `input_closed` (part of a line, then the writer closes: end of input), `input_eof` (a pipe closed before the start), `input_stop` (`qbrt_host_stop` at an input wait that never ends), `input_watchdog` (poll budget 0, `qbooster --watchdog`), and the existing `end` (stdin `/dev/null`).
- `scripts/libretro-test.sh` runs `runtime/tests/libretro/end.bas` as a core whose frontend's stdin is a pipe that never ends (`retro-frontend --open-stdin`): END's prompt must finish with the headless build's output. With the headless check in the core it waited on the frontend's stdin and the run timed out.
- `console_inkey_end` (blessed from qb64pe): `INKEY$` in a console-only program gives no key, and END's prompt follows; run straight and host-driven.
- The END prompt conformance cases (`end_prompt`, `end_implicit`, `win_end`, `win_end_implicit` and every case that ends with END or by falling off its end) run straight and host-driven (`make test`, `make test EXEC=host`, the zero budget with `--watchdog`).
- Desktop host by hand: a program at the END prompt fed `(sleep 1; echo hi)` returned after 1.02 s with 0.00 s user and system time at the default budget; with `QBRT_POLL_BUDGET_NS=0`, 0.05 s user and 0.15 s system over the same second. A closed stdin (`<&-`) ends the prompt in both modes.
