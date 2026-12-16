# ADR-1222: Host-driven SDL2: every SDL call runs on the host thread through host calls; the program's side decides what it sees, at the same points as straight through

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** #222 (this decision), #63, #69, #72, #73; ADR-1054, ADR-1055, ADR-1056, ADR-1057, ADR-1062, ADR-1069

## Context

ADR-1062 decision item 2 says of the mobile and macOS hosts: "the program thread never calls the window system; the host thread presents the staged frame". Its implementation note (#63) kept every platform call on the program's side, the sdl2 backend's included, so in desktop host-driven mode the SDL2 window was created, pumped and presented on the program thread. That works on Linux (X11, SDL's dummy drivers); macOS and the mobile platforms need the window, its events and presentation on the host's main thread.

Where the sdl2 backend (ADR-1054) calls SDL, before this change (`runtime/backends/sdl2/sdl2.c`, `pads.c`):

- the window: created at the first frame it shows (`SDL_InitSubSystem(SDL_INIT_VIDEO)`, `SDL_CreateWindow`, renderer, texture), a frame copied and presented (`SDL_UpdateTexture`, `SDL_RenderPresent`), full screen applied at the next frame;
- events (`SDL_PollEvent`), read at each `_DISPLAY` frame, at `_EXIT`, in every read of the input pump, during sleeps (every 4 ms) and when the clock is read 4 ms or more after the last read (`TIMER`, the poll budget's own clock reads); key, mouse and focus events become platform events (ADR-1055), joystick events controller events (ADR-1056), a close request ends the program (`qbrt_system(0)`) unless `_EXIT` has been called;
- automatic display: while `_AUTODISPLAY` is on, the display page is shown at most every 16 ms when events are read from the clock or a sleep;
- the audio device (`SDL_OpenAudioDevice`, `SDL_QueueAudio`, `SDL_GetQueuedAudioSize` for `_SNDRAWLEN`; ADR-1057);
- the joystick subsystem (pads.c), opened at the first device function;
- `SDL_Quit` at shutdown.

What the program sees depends on when these happen: `_SNDRAWLEN` is the device queue at the moment it is read, `_MOUSEX` the place the window last drew the screen, `_KEYHIT` the events read so far, and a close request ends the program at the read that finds it.

### Options

**(a) Stage between yields.** `qbrt_plat_present_frame` copies the frame; at each yield the host presents the newest staged frame, reads the window's events into a queue and shows the display page for automatic display; the program reads the queue. This is what the libretro core does for a frontend that calls it once a frame (ADR-1069 item 3). For SDL it moves every point above to the yields: events arrive at a frame, a wait or the poll budget (16.7 ms by default) instead of every 4 ms and at every read; `_SNDRAWLEN` would read a queue length staged at the last yield, which runs behind the device by up to the budget; a close request would end the program at a yield. Automatic display would need the display page copied at every yield it might be shown at (the host must not call runtime functions, ADR-1062 item 5). The program would see different input timing and a different audio queue in host-driven mode than straight through.

**(b) Host calls.** The mechanism gets one more hand-over: the program thread hands a function to the host thread and waits while the host runs it, inside the step the host is already in; the host's step does not return. Every SDL call of the backend runs this way. What the program sees is decided on the program's side, at the same points and from the same values as straight through; only the thread that touches SDL changes. Cost: one hand-over per host call (measured below). A host that owns its loop (macOS's main thread in `qbrt_host_main`, an iOS animation callback, an Android activity) only has to step the program; SDL runs on its thread whenever the program needs it.

(b) is taken: the issue's acceptance is that conformance, the render harness and the playthrough are identical in both modes, and (b) makes the same SDL calls in the same order as straight through.

## Decision

1. **Host calls.** `platform.h` section 9 gains `qbrt_plat_ctx_call(fn, arg)`: on the program's context it hands `fn(arg)` to the host's context and returns once it has run; the host runs it inside `qbrt_plat_ctx_resume`, which returns only at a yield or the end, so the host's loop never sees it and strict alternation holds (exactly one thread runs; the mutex hand-over orders memory). Called anywhere else, `fn` runs at once. The runtime's `qbrt_host_call(fn, arg)` (`core/qbrt.h`) is a plain call straight through and a host call host-driven. In `runtime/backends/thread/qbrt_thread.c` the program sets the call under the mutex and hands the turn to the host; the host, woken in `qbrt_plat_ctx_resume`, runs it and hands the turn back.
2. **The sdl2 backend has two sides.** `runtime/backends/sdl2/program.c` defines the platform calls the window layer replaces (layer.h) and includes no SDL header. `sdl2.c` and `pads.c` make every SDL call, only inside host operations (`qbrt_sdl2_op_*`, declared in layer.h: show a frame, read events, fetch an input event or a controller event, the screen's place, full screen, the audio device, shutdown), which program.c runs through `qbrt_host_call`. Their only state the program's side reads between operations is the video state, the count of close requests read and the time a frame was last shown.
3. **Decisions stay on the program's side, at the same points.** program.c decides when events are read (the same 4 ms clock, sleeps, frames, `_EXIT`, input and device reads), when automatic display shows the display page (the same 16 ms clock; `qbrt_gfx_window_page` is read on the program's side and the host shows the page while the program waits), and what a close request does: the read counts it, and after the operation program.c calls `qbrt_system(0)`, or counts it for `_EXIT`. Straight through the close is acted on once the events read with it are queued, instead of in the middle of the read; the program ends either way.
4. **Automatic display on such hosts** presents as straight through: from the program's clock and sleep reads, at most every 16 ms, on the host thread. A poll yield still presents nothing (ADR-1062 implementation note), so the headless frame output and the frames a host sees from `_DISPLAY` are the same in both modes.
5. **What does not move:** `qbrt_plat_init`, `qbrt_plat_shutdown`, the headless backend's console, files, clock, frame and WAV output, and the input and controller scripts stay on the program's side. SDL starts on first use in a host operation, so on the host thread. A required window or audio device that does not open (`QBRT_WINDOW_REQUIRED=1`, `QBRT_AUDIO_REQUIRED=1`) still exits the process with status 1, now from the host thread.
6. **Tests.** `scripts/host-test.sh --sdl2` builds the runtime with the sdl2 backend into `build/host-sdl2` with `sdl2.c` and `pads.c` compiled with `-finstrument-functions` (`make SDL2_HOST_CFLAGS=...`), checks with `nm` that no other object of the archive refers to an SDL function, and runs every handshake test under SDL's dummy drivers with a window and an audio device required. The host driver, built with `QBRT_HOST_TEST_SDL2`, records every function entry of `sdl2.c` and `pads.c` (`__cyg_profile_func_enter`): any on a thread other than its own fails the test, and for a test with `--expect-window` (`window`, `window_stop`) the host thread must have shown frames (`qbrt_sdl2_op_show`) and read events (`qbrt_sdl2_op_input`, `_pump`, `_pad_poll`). With `nm` showing that only those two objects call SDL, this shows that no SDL call is made on the program thread. `window` shows a `_DISPLAY` frame, reads keys, the mouse, controllers, the audio queue, full screen and `_EXIT`, then waits with automatic display on; `window_stop` is stopped by the host while it shows frames, so its shutdown runs as a host call inside `qbrt_host_stop`. Their traces are also checked headless and straight through (host-test.sh's comparison). CI's `host-driven` job runs `--sdl2` plain, under ThreadSanitizer and under AddressSanitizer with UBSan; `sss-game-sdl2` runs SSS's render scenes and playthrough host-driven as well as straight through.

## Consequences

- The program sees the same in both modes by construction: the same SDL calls, in the same order, at the same points of the program. Desktop host-driven mode now runs the window the way macOS and the mobile hosts need it.
- Each host call costs one hand-over each way. Per SSS frame that is one for the frame, one per event read and one per `_SNDRAWLEN` or `_SNDRAW` push (measured below).
- The headless and libretro backends make no host calls; libretro keeps staging (ADR-1069), which a frontend that calls the core once a frame needs.
- macOS and the mobile platforms are not built or run with the sdl2 backend by CI: this change removes the reason they could not work (SDL on the program thread); whether SDL2 runs on them is established by #72, #73 and a macOS SDL2 build, not here.
- The browser (#64) has no second thread; with JSPI or Asyncify the program's context is the host's thread, and a host call is a plain call.

## Evidence

- `runtime/backends/thread/qbrt_thread.c` (`qbrt_plat_ctx_call`, `qbrt_plat_ctx_resume`), `runtime/core/qbrt_host.c` (`qbrt_host_call`), `runtime/backends/sdl2/program.c`, `sdl2.c`, `pads.c`, `layer.h`.
- `scripts/host-test.sh --sdl2`, `runtime/tests/host/window.bas`, `window_stop.bas`, `host_driver.c`. In the dev container: `window` reports 7 frames shown (the `_DISPLAY` frame and 6 of automatic display during its 0.1 s wait) and 37 event reads on the host thread, 0 entries on the program thread. With a call to `qbrt_sdl2_op_pump` added at the start of the generated `qbrt_program` (a scratch copy, not committed) the driver reports 2 entries on the program thread and fails with status 99.
