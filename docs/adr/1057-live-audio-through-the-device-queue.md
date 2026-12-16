# ADR-1057: Live audio feeds the sdl2 backend's device queue; tests keep the accumulating queue

- **Status:** Proposed
- **Date:** 2026-12-15
- **Related:** #57, #39, #53, #54; ADR-0005, ADR-1047, ADR-1053

## Context

A person playing SSS on the sdl2 build must hear what the audio oracle already checks offline (ADR-1053: 44 renders byte-identical to the qb64pe builds; `QBRT_AUDIO_WAV` captures what the program pushes, ADR-1047). The runtime's raw queue (`runtime/snd/qbrt_snd.c`) stages `_SNDRAW` frames and hands them to the backend through three calls of `platform.h`: `qbrt_plat_push_audio`, `qbrt_plat_audio_rate` and `qbrt_plat_audio_queued` (ADR-0005). The headless device never plays (the queue only grows) unless `QBRT_AUDIO_DRAIN=realtime` makes it drain against the clock.

What qb64pe 4.5.0 does (`internal/c/parts/audio/audio.cpp`):

- `_SNDRATE` is `ma_engine_get_sample_rate`: the rate miniaudio's default device was opened at, its native rate. miniaudio falls back to its null device when no other backend works, which plays at 48000 Hz in real time; that is what the blessed cases saw in the dev container and on a host without a sound card.
- `_SNDRAW` appends to the producer half of a ping-pong `RawStream`; miniaudio's callback reads from the consumer half and swaps when it is empty. `_SNDRAWLEN` is (consumer frames left + producer frames) / rate: the frames not yet handed to the device callback. Frames the device already holds in its own period buffer are not counted.
- The stream plays silence when it runs dry and goes on when frames arrive again.

SSS tops its queue up to `AUDIO_BUFFER_TARGET` (0.1 s) once per frame in `MUS_Fill` (`(AUDIO_BUFFER_TARGET - _SNDRAWLEN) * SAMPLE_RATE` frames) and keeps the crawl text in step with the voice through `_SNDRAWLEN`, so the queue length a backend reports decides how far ahead the game generates and how the crawl lines up.

`PLAY`, `SOUND`, `BEEP`, `_SNDPLAY` and `_SNDPLAYING` are not implemented in qbooster; only the default raw queue is (ADR-0005). There is no mixer beyond that queue.

## Decision

- `platform.h` keeps its three audio calls; they already are the streaming sink: the backend opens its device at the first call and reports its rate (`qbrt_plat_audio_rate`), takes interleaved stereo float frames in blocks (`qbrt_plat_push_audio`), and reports the frames not yet handed to the device (`qbrt_plat_audio_queued`). The device, not the program, chooses the rate, as in qb64pe, and the stream is stereo float, as qb64pe's `RawStream` is, so an explicit open with rate and channels would carry nothing. `qbrt_snd.c` is unchanged: the samples and their order are what the oracle checks.
- `QBRT_AUDIO_DRAIN` selects how pushed audio is played, on every backend:
  - `never`: the queue only grows and nothing is played (ADR-0005's deterministic queue); the sdl2 backend then opens no audio device;
  - `realtime`: the queue plays at the device rate: the headless backend against the clock, the sdl2 backend on an SDL audio device;
  - unset: `never` on headless, `realtime` on sdl2, so a person running an sdl2 build hears it. Any other value is refused with exit status 2.
- `scripts/conformance.sh` and `scripts/sss-tests.sh` run every program with `QBRT_AUDIO_DRAIN=never` unless the case sets it with an `' env:` line, so the accounting cases (`snd_raw`, `snd_raw_file`) and the SSS tests give the same results on both backends.
- `QBRT_AUDIO_WAV` keeps capturing every pushed frame, before it reaches any device; its header carries the rate of the frames pushed.
- `conformance/snd_raw_realtime.bas` (`' env: QBRT_AUDIO_DRAIN=realtime`) pins, as ranges and orderings only: a positive rate; a queued second plays no faster than `TIMER`, only falls while nothing is pushed and drains in about a second; topping up to 0.1 s as `MUS_Fill` does reaches the target, never exceeds it, and plays no more than the time taken and at least half of it. `conformance/snd_raw_play.bas` feeds half a second of distinct nonzero frames the same way and plays them out; it is also the program whose played audio is compared with its capture.

## Consequences

- An sdl2 build run by hand plays its audio; under the test scripts it behaves as headless. A real-time case runs on whichever device the backend has.
- Raw `_SNDRAW` frames still wait in the runtime's stage until 1024 have gathered or the program calls `_SNDRAWLEN`, `_SNDRAWDONE`, END or SYSTEM; a program that never polls hears its last partial block late. SSS polls once per frame.
- No blessed case pins `PLAY`, `SOUND` or `_SNDPLAYING`: qbooster does not compile them.

## Evidence

- `conformance/snd_raw_realtime.bas`, blessed natively with qb64pe 4.5.0; `scripts/dev.sh scripts/bless.sh --check snd_raw_realtime snd_raw snd_raw_drain` gave "same" three times in a row.
- `scripts/headless-output-test.sh`: a bad `QBRT_AUDIO_DRAIN` is refused.
- qb64pe 4.5.0 `internal/c/parts/audio/audio.cpp`: `RawStream::GetSampleFramesRemaining`, `RawStream::OnRead`, `AudioEngine::GetSampleRate`.
