# ADR-0005: Headless audio queue: 48000 Hz, accumulating, optional real-time drain

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issues #12, #14, #16; ADR-0004

## Context

qb64pe's console-only build links a stub audio device. Observed with `conformance/snd_raw.bas` and `conformance/pending/snd_raw_drain.bas` (qb64pe 4.5.0, Linux):

- `_SNDRATE` is 48000.
- `_SNDRAWLEN` is a DOUBLE in seconds: queued frames / 48000 (`_SNDRAW` x1 gives `2.083333333333333D-05`; 4800 mono calls give 4800 frames).
- A mono `_SNDRAW v` and a stereo `_SNDRAW l, r` each add one frame; out-of-range samples are accepted and counted; `_SNDRAWDONE` does not change the length.
- The queue drains in real time (a 0.1 s queue reads 0 after `_DELAY 0.3`). That is timing dependent, so it cannot be a byte-exact conformance value.

SSS calls `_SNDRAWLEN` only in `MUS_Fill`, to top the buffer up to `AUDIO_BUFFER_TARGET` (0.1 s), and treats a rate of 0 as "no device". No SSS console test reads `_SNDRAWLEN` or `_SNDRATE` directly; `narr_sync_test` models the device itself.

## Decision

- `platform.h` gains `qbrt_plat_audio_rate()` (0 means no device) and `qbrt_plat_audio_queued()` (frames pushed and not yet played). The runtime stages `_SNDRAW` samples and pushes them with `qbrt_plat_push_audio`; `_SNDRAWLEN` is (backend queue + staged) / rate.
- The headless backend reports 48000 Hz and discards samples. By default it never plays anything: the queue only grows. This is deterministic, and a program that tops the buffer up to a target (`MUS_Fill`) writes it once and then idles, like a stalled device.
- With `QBRT_AUDIO_DRAIN=realtime` in the environment, the headless device plays at 48000 frames per second against the monotonic clock, as qb64pe does. `conformance/snd_raw_drain.bas` uses it.

## Consequences

- Default headless behaviour differs from qb64pe's real-time drain; accumulation, rate and frame counting match it.
- Only the default raw queue is covered. `_SNDOPENRAW` handles (a per-handle queue, `_SNDRAWLEN(h)`, `_SNDRAW l, r, h`, `_SNDRAWDONE h`) are not implemented; SSS does not use them.
- Samples are not clamped. With `QBRT_AUDIO_WAV` set the headless device also writes every pushed sample to a WAV file, and the samples still staged are pushed at END and SYSTEM (ADR-1047).

## Evidence

`conformance/snd_raw.bas` (graduated: qbooster compiles `_SNDRATE`, `_SNDRAW`, `_SNDRAWLEN`, `_SNDRAWDONE`); `conformance/snd_raw_drain.bas` (graduated with `_DELAY`, ADR-1087; its first lines carry `' env: QBRT_AUDIO_DRAIN=realtime`, which `scripts/conformance.sh` sets for the run).

## Addendum: `QBRT_AUDIO_DRAIN` on every backend (ADR-1057)

`QBRT_AUDIO_DRAIN` also accepts `never`, the headless default, and any value other than `never` or `realtime` is refused with exit status 2. The variable now selects the drain on every backend; the sdl2 backend defaults to `realtime` on its audio device, and the test scripts set `never` unless a case sets it (ADR-1057).
