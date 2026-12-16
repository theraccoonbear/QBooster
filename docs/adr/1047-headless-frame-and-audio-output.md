# ADR-1047: The headless backend writes presented frames as PNG and audio as WAV on request

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issues #47, #46, #49, #38; ADR-0004, ADR-0005, ADR-1041, ADR-1042

## Context

Render-scene comparison (#49) and audio checks need what a program shows and plays, not only what it prints. The headless backend dropped both: `qbrt_plat_present_frame` discarded its frame and `qbrt_plat_push_audio` only counted frames (ADR-0005).

Facts that shape the design:

- Frames reach the backend only from the `_DISPLAY` statement of a program whose screen is shown and is a 32-bit image. qb64pe's `_DISPLAY` does nothing under `$SCREENHIDE` until `_SCREENSHOW` (`win_autodisplay_hidden`, `win_screenshow`), and the runtime presents nothing while automatic display is on, as there is no display thread.
- `_SAVEIMAGE ..., _DISPLAY` right after `_DISPLAY` saves the frame just presented: both read the display page, which nothing changes in between (`win_display_saveimage`). SSS's render tests compare exactly such files (`shot-N.png`).
- `_SAVEIMAGE` already writes qb64pe's PNG bytes with qb64pe's encoder (ADR-1042).
- Frame and audio output has no qb64pe equivalent, so it cannot be blessed. #47 proposed runtime C drivers (ADR-0004); since qbooster now compiles `_DISPLAY`, `_SAVEIMAGE` and `_SNDRAW`, the `.bas` cases themselves can drive the check, which is the test CLAUDE.md names as the real one.

## Decision

- The headless backend reads three environment variables at startup; with none set it writes nothing and behaves as before:
  - `QBRT_FRAME_DIR=DIR`: every presented frame is written as `DIR/frame-NNNNNN.png`, N counting presented frames from 0 (zero-padded to six digits). DIR is created if it does not exist.
  - `QBRT_FRAME_EVERY=N`: only frames whose number is a multiple of N are written (default 1); anything but a positive integer stops the program with exit status 2.
  - `QBRT_AUDIO_WAV=FILE`: every sample frame pushed to the device is appended to FILE, a WAV file of interleaved stereo 32-bit IEEE float samples (format 3, 44-byte header) at the device rate, 48000 Hz. The header's sizes are rewritten after each push, so the file is complete whenever the program stops.
- A relative DIR or FILE is resolved against the directory the program was started in, before the runtime moves to the executable's directory.
- Frames are encoded by `qbrt_png_encode_argb` (`runtime/gfx/qbrt_imagefile.c`), the function `_SAVEIMAGE` uses, so a frame file is byte for byte the file `_SAVEIMAGE` writes of the same pixels. The backend calls it and writes with its own file access; nothing changes in `platform.h` for this.
- The WAV holds the floats as pushed, unclamped (ADR-0005). The runtime pushes the samples it still stages at END and SYSTEM, so the file holds every `_SNDRAW` sample of a program that ends normally. A runtime error that ends the program skips that push.
- A frame or WAV file that cannot be written stops the program with a message on stderr and exit status 1: the output exists only for tests, where a silent gap would hide a failure.
- `scripts/headless-output-test.sh`, run by `make test`, builds `conformance/win_display_frames.bas` (five frames, each saved with `_SAVEIMAGE ..., _DISPLAY`, then drawing never presented) and `conformance/snd_raw_file.bas` (mono and stereo `_SNDRAW`, each sample also written with `PUT` as `MKS$`), runs them with the variables set and unset, and checks: stdout equals the blessed output; exactly the expected frame files exist, each equal to the matching `_SAVEIMAGE` file; the WAV header fields and that the WAV data equals the `PUT` file; nothing is written when the variables are unset; `QBRT_FRAME_EVERY=0` is refused. Both cases are ordinary blessed conformance cases as well.

## Consequences

- Render harnesses (#49) can capture every frame of a headless run, or every Nth, without changing the program; SSS's own `--screenshot-at` files remain the comparison its goldens use.
- Frames are written only at `_DISPLAY`. A program that relies on automatic display presents nothing headless; qb64pe would show such frames at its display thread's pace, which is not deterministic.
- Writing a PNG per frame is slow (stb_image_write at compression level 100); `QBRT_FRAME_EVERY` bounds the cost.
- Audio written to the WAV is what the device was given, in order, not what a real device would have played by a given time.
- The WAV check relies on qbooster's own mapping of mono `_SNDRAW v` to the stereo frame (v, v), which the case's `PUT` mirrors; qb64pe has no file output to compare it with.

## Evidence

`scripts/headless-output-test.sh`; `conformance/win_display_frames.bas` (window case, blessed under Xvfb; `--check` gave the same output five times in a row) and `conformance/snd_raw_file.bas`; `runtime/backends/headless/headless.c`; `win_display_saveimage`, `win_screenshow`.
