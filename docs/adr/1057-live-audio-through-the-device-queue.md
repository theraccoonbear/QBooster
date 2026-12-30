# ADR-1057: Live audio feeds an SDL audio device through SDL_QueueAudio; tests keep the accumulating queue

- **Status:** Accepted; `SDL_QueueAudio` replaced by a callback over a queue for each voice in ADR-1622
- **Date:** 2026-12-15
- **Related:** #57, #39, #53, #54, #622; ADR-0005, ADR-1047, ADR-1053, ADR-1054, ADR-1622

> **ADR-1622:** the device is fed by a callback, because `SDL_QueueAudio` cannot mix a voice into what it already holds. What this record says about `_SNDRAWLEN`, `QBRT_AUDIO_DRAIN`, the device's rate, the capture and a missing device still holds: the length is the raw samples that the callback has not read, the number `SDL_GetQueuedAudioSize` gave.

## Context

A person playing SSS on the sdl2 build must hear what the audio oracle already checks offline (ADR-1053: 44 renders byte-identical to the qb64pe builds; `QBRT_AUDIO_WAV` captures what the program pushes, ADR-1047). The runtime's raw queue (`runtime/snd/qbrt_snd.c`) stages `_SNDRAW` frames and hands them to the backend through three calls of `platform.h`: `qbrt_plat_push_audio`, `qbrt_plat_audio_rate` and `qbrt_plat_audio_queued` (ADR-0005). The headless device never plays (the queue only grows) unless `QBRT_AUDIO_DRAIN=realtime` makes it drain against the clock.

What qb64pe 4.5.0 does (`internal/c/parts/audio/audio.cpp`):

- `_SNDRATE` is `ma_engine_get_sample_rate`: the rate miniaudio's default device was opened at, its native rate. miniaudio falls back to its null device when no other backend works, which plays at 48000 Hz in real time; that is what the blessed cases saw in the dev container.
- `_SNDRAW` appends to the producer half of a ping-pong `RawStream`; miniaudio's callback reads from the consumer half and swaps when it is empty. `_SNDRAWLEN` is (consumer frames left + producer frames) / rate: the frames not yet handed to the device callback. Frames the device already holds in its own period buffer are not counted. The vectors have no capacity limit: `_SNDRAW` never refuses a frame.
- The stream plays silence when it runs dry and goes on when frames arrive again.

SSS tops its queue up to `AUDIO_BUFFER_TARGET` (0.1 s) once per frame in `MUS_Fill` (`(AUDIO_BUFFER_TARGET - _SNDRAWLEN) * SAMPLE_RATE` frames) and keeps the crawl text in step with the voice through `_SNDRAWLEN`, so the queue length a backend reports decides how far ahead the game generates and how the crawl lines up.

`PLAY`, `SOUND`, `BEEP`, `_SNDPLAY` and `_SNDPLAYING` are not implemented in qbooster; only the default raw queue is (ADR-0005). There is no mixer beyond that queue.

## Decision

- **The sink.** `platform.h` keeps its three audio calls; they already are a streaming sink: the backend opens its device at the first call and reports its rate (`qbrt_plat_audio_rate`), takes interleaved stereo float frames in blocks (`qbrt_plat_push_audio`), and reports the frames not yet handed to the device (`qbrt_plat_audio_queued`). The device, not the program, chooses the rate, as in qb64pe, and the stream is stereo float, as qb64pe's `RawStream` is, so an explicit open with rate and channels would carry nothing. `qbrt_snd.c` is unchanged: the samples and their order are what the oracle checks.
- **The sdl2 device.** `layer.h` renames the three calls; `sdl2.c` passes every block to the headless backend first (so the `QBRT_AUDIO_WAV` capture holds exactly what is queued), then queues it with `SDL_QueueAudio` on SDL's default output device, opened at the first audio call with 2 channels of `AUDIO_F32SYS` and a period of the smallest power of two frames at least rate / 100 (512 at 48000 Hz, about 10 ms, as miniaudio's default period). It asks for the default device's own rate when SDL reports one (`SDL_GetDefaultAudioInfo`, SDL 2.24 and later), else 48000 Hz, allows SDL to change only the rate, and reports the rate it got as `_SNDRATE`. `qbrt_plat_audio_queued` is `SDL_GetQueuedAudioSize` in frames.
- **Why `SDL_QueueAudio` and not a callback with a ring buffer.** `SDL_GetQueuedAudioSize` counts the bytes queued and not yet handed to the device callback, which is exactly what qb64pe's `_SNDRAWLEN` counts, so SSS's top-up and crawl lock see the same numbers. SDL's queue grows as needed, as qb64pe's vectors do, so no push is ever refused and nothing is dropped; a ring would need a capacity, a second accounting and its own lock. SDL plays silence when the queue is empty, as `RawStream` does. Latency is the same either way: the program's own target (0.1 s for SSS) plus one device period, since the queue adds no buffering of its own.
- **`_SNDRAWDONE`** stays what it is on headless: it hands the staged frames to the device (`qbrt_snd.c`). `_SNDRAWLEN` does the same before it reads the queue, so at that moment the device queue is the whole length.
- **`QBRT_AUDIO_DRAIN`** selects how pushed audio is played, on every backend:
  - `never`: the queue only grows and nothing is played (ADR-0005's deterministic queue); the sdl2 backend opens no audio device;
  - `realtime`: the queue plays at the device rate: the headless backend against the clock, the sdl2 backend on its SDL device;
  - unset: `never` on headless, `realtime` on sdl2, so a person running an sdl2 build hears it. Any other value is refused with exit status 2.
- **No device.** When SDL cannot start audio or open a device, the sdl2 backend writes one line to stderr (`sdl2: ...; audio plays to no device`) and the headless queue drains in real time at 48000 Hz, as qb64pe falls back to miniaudio's null device; `QBRT_AUDIO_REQUIRED=1` makes that an exit with status 1, which CI sets. The issue's sketch of rate 0 for no device is not followed: qb64pe reports 48000 there.
- **Debug log.** `QBRT_AUDIO_LOG=1` makes the sdl2 backend write the shortest and longest queue it reported in each second to stderr, for the check that SSS's queue stays near its 0.1 s target.
- **Tests.** `scripts/conformance.sh` and `scripts/sss-tests.sh` run every program with `QBRT_AUDIO_DRAIN=never` unless the case sets it with an `' env:` line, so the accounting cases (`snd_raw`, `snd_raw_file`) and the SSS tests give the same results on both backends. Two blessed cases carry `' env: QBRT_AUDIO_DRAIN=realtime` and print only ranges and orderings, never clock values:
  - `snd_raw_realtime`: a positive rate; a queued second plays no faster than `TIMER`, only falls while nothing is pushed, and drains in more than 0.9 s and less than 4 s; topping up to 0.1 s as `MUS_Fill` does reaches the target, never exceeds it, and plays no more than the time taken and something (the earlier bound "at least half of it" failed once on a loaded macOS runner, issue #624: a played-per-second bound measures how long the audio thread was descheduled; the drain limit of 4 s is the case's lower bound on speed);
  - `snd_raw_play`: half a second of distinct nonzero frames fed by a `MUS_Fill`-style loop, then played out until `_SNDRAWLEN` is 0.
- `scripts/sdl2-audio-test.sh` (the sdl2 CI job; needs the dev image) runs them under SDL's disk driver, which writes what the device plays to a file in real time, and checks that the played frames, with the silence of underruns left out, are frame for frame the `QBRT_AUDIO_WAV` capture; that `never` opens no device; and the no-device fallback and `QBRT_AUDIO_REQUIRED=1`.

## Consequences

- An sdl2 build run by hand plays its audio; under the test scripts it behaves as headless. A real-time case runs on whichever device the backend has (CI: SDL's dummy and disk drivers).
- The `QBRT_AUDIO_WAV` header carries the rate of the frames pushed, so a capture from a 44100 Hz device says 44100.
- Raw `_SNDRAW` frames still wait in the runtime's stage until 1024 have gathered or the program calls `_SNDRAWLEN`, `_SNDRAWDONE`, END or SYSTEM; a program that never polls hears its last partial block late. SSS polls once per frame.
- At END and SYSTEM the device is closed and what is still queued is not played, as qb64pe shuts its engine down.
- How it sounds (crackle, drift against the crawl) is checked by a person: the disk driver shows the samples reach the device in order, not that a real device keeps up.
- No blessed case pins `PLAY`, `SOUND` or `_SNDPLAYING`: qbooster does not compile them.

## Evidence

- `conformance/snd_raw_realtime.bas` and `conformance/snd_raw_play.bas`, blessed natively with qb64pe 4.5.0; `scripts/dev.sh scripts/bless.sh --check` of them, `snd_raw` and `snd_raw_drain` gave "same" in the dev container (three runs for `snd_raw_realtime`).
- In the dev image with `BACKEND=sdl2`, `scripts/conformance.sh snd_raw snd_raw_drain snd_raw_realtime snd_raw_play snd_raw_file` under `SDL_AUDIODRIVER=dummy` and `QBRT_AUDIO_REQUIRED=1`: 5 passed.
- `scripts/dev.sh scripts/sdl2-audio-test.sh`, three runs: all passed; "capture 24000 frames; device file 34816 frames, 24000 not silent" (34816 = 68 periods of 512 frames; one run 34304).
- qb64pe 4.5.0 `internal/c/parts/audio/audio.cpp`: `RawStream::GetSampleFramesRemaining`, `RawStream::OnRead`, `AudioEngine::GetSampleRate`; SSS `src/audio/music.bas` `MUS_Fill`.
