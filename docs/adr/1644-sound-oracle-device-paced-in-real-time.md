# ADR-1644: the sound oracle drains qb64pe's capture device at the pace of a real device

- **Status:** Accepted
- **Date:** 2026-12-26
- **Related:** #644, #339; ADR-1339, ADR-1053, ADR-1331

## Context

The oracle workflow's `sound-check` job failed with `mix_raw_voices (qb64pe): the frames of mix_ref_voices are not in its capture` (run 51953738463) and passed on other heads of the same branch. The cause is in how the oracle captures qb64pe, not in qbooster.

qb64pe's console build plays through miniaudio's ALSA backend, and `scripts/sound-oracle.sh` points ALSA's default PCM at a `file` plugin over a `null` slave. The `null` slave is always ready and never makes the device thread wait, so miniaudio's device thread calls back as fast as the CPU allows instead of once per period. Measured in the dev container:

- a program that sets a sound going and ends 0.52 s later (`_SNDRAW`, `PLAY "MB ..."`, 80000 further `_SNDRAW`, `_DELAY .5`) printed `after loop` at 0.022 s and wrote a capture of 286187 frames (about 6 s at 48000 frames a second) in a run that lasted 0.52 s: the device ran faster than real time and filled the gaps with zeros;
- `PLAY(0)` read 0 right after the 80000-frame loop (0.022 s into the run) although the voices last 1.4 s, since the device consumed the queue as fast as it was filled.

`PLAY` with several strings queues the voices' blocks while their raw streams are paused and then un-pauses the streams one after the other (`ResumePSGs` in `internal/c/parts/audio/audio.cpp`: one atomic store per stream). A device callback that falls between two of those stores starts one voice a period (480 frames) before the other. With a callback every few tens of microseconds the chance of that is large; with one callback every 10 ms it is negligible. Captures of `mix_raw_voices` from the unpaced device (one capture per run, 38 runs, the same binary):

- 12 of 38 captures had one voice 480 frames ahead of the other (the first frames of the sum were 0.3535534, one voice, where the twin's were 0.7071068, both), so the frames of `mix_ref_voices` were not in the capture;
- the twin `mix_ref_voices` alone: 2 of 40 captures, the same 480-frame skew.

`--check` repeated a capture up to four times, which hid the twin's rate (about 5 % a capture) and left `mix_raw_voices` failing about one run in 100 (0.3^4).

## Decision

The oracle takes qb64pe's capture at the pace of a real device.

- The `file` plugin writes to a FIFO, and `scripts/sound-pace.c` runs the program as its child and drains the FIFO into the capture at 48000 frames of 8 bytes a second. The FIFO is held at one page (4096 bytes, 512 frames), so the device thread's write blocks and it calls back once per period, as it does on a sound card.
- The program therefore runs for the time its sound lasts, and the capture is complete when it ends: the device has consumed every frame the program queued before the program's own end, so no capture is cut short by the process ending before the device drained.
- `--check` takes one capture per case. The retry of up to four captures is removed: a capture that differs from the recorded sum or does not contain the twin's frames fails the check. `--bless` still takes the sum two of three captures agree on, and stays the only writer of `expected.txt`.
- The crash-at-end rerun (up to three runs of a program that exits non-zero) stays: it is about the process, not the frames.
- The qbooster build is unchanged.

## Consequences

- A case lasts as long as its sound: the full `--check` takes about as long as the sum of the cases' durations (see Evidence), instead of seconds.
- The pacer is Linux-only (`F_SETPIPE_SZ`, `CLOCK_MONOTONIC` timers) and is built only for the qb64pe builds, which already run only on x86-64 Linux in the container (ADR-1036, ADR-1331).
- The recorded sums in `conformance/sound/expected.txt` are unchanged: every case matches them on a paced capture.
- The 480-frame skew is a property of qb64pe on an unpaced device; on a paced one it needs a callback inside two adjacent stores and was not seen in the runs below. A skew that does occur now fails the check and is a defect to diagnose, not to retry.

## Evidence

- `mix_raw_voices`, one qb64pe capture per run against the same `mix_ref_voices` capture: unpaced 12 failures in 38 runs; paced 0 in 250 runs (100 on an idle machine, 150 while `make test` and `--bless` ran alongside).
- `scripts/dev.sh scripts/sound-oracle.sh --check` with one capture per case: all 65 cases match `expected.txt`, in about 4.7 minutes. Before the programs waited on all four voices, six cases (`play_voices4`, `play_voices_state`, `sound_voice1`, `sound_voice3`, `wave_frames`, `wave_frames_more`) came out short, their sound cut off at the program's end.
- `scripts/dev.sh scripts/sound-oracle.sh --bless` reproduces `conformance/sound/expected.txt` byte for byte.
- Teeth: a qbooster build that halves the raw samples in `qbrt_snd_poll`, and one that reverses the order the streams are added in, each fail `scripts/sound-oracle.sh mix_ref_voices mix_raw_voices` with `the frames of mix_ref_voices are not in its capture`.
