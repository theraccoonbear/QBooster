# ADR-1622: What SOUND and PLAY start goes on by itself: a queue for each voice in the backend

- **Status:** Accepted
- **Date:** 2026-12-29
- **Related:** #622, #846, #339, #879 (raw samples in the page); ADR-0005, ADR-1057, ADR-1062, ADR-1066, ADR-1069, ADR-1339, ADR-1644

## What a program must hear

1. What `SOUND` or `PLAY` starts is heard at once and goes on, whatever the program does next: it waits, it loops on `INKEY$`, `TIMER` or `_DISPLAY`, or it only computes.
2. A voice started while others play is heard together with them. Its own later notes follow its earlier ones.
3. The voices of one `PLAY`, or of `SOUND WAIT` and `SOUND RESUME`, start on the same frame.
4. `PLAY(n)` and the waits of `MF` give what they gave before.
5. `_SNDRAW` and `_SNDRAWLEN` are unchanged for a program that uses neither `SOUND` nor `PLAY`: the same frames in the same order, the same lengths. (In the page a stream is since heard 12.5 ms later, see below.)
6. When the program ends or is stopped, nothing of it is heard any more. The libretro core is the exception, as before: it hands the frontend all that is still queued in the last `retro_run` (ADR-1069), and the frontend decides what becomes of it.

## Context

qb64pe gives every voice, and the default raw queue, a stream of its own (`RawStream` in `internal/c/parts/audio/audio.cpp`, read): the statement fills the stream under a mutex, and the audio device's thread reads all streams and adds them up. The program has no part in that.

ADR-1339 kept the notes in the runtime's mixer until the program waited or polled, and then handed the sum to the backend. Two faults came of it, measured in #622 and #846: a program that looped on `INKEY$`, `TIMER` or `_DISPLAY`, or computed, was silent for as long as the loop ran; and a voice started after a hand-on was heard behind the sound that the backend held, not with it.

## Decision

- **A queue for each voice, filled by the statement.** `qbrt_plat_push_voices` takes the frames of up to four voices that start together; `SOUND` and `PLAY` call it before they return, and before the wait of `MF`. The runtime computes all frames of a statement inside it, so nothing has to be fed later and no place where a program waits has to remember the sound. `_SNDRAW` keeps its path: blocks of 1024 frames, or what there is at a wait, through `qbrt_plat_push_audio`.
- **`QBRT_AUDIO_DRAIN=never` keeps the mixer.** Nothing plays there, so no moment exists at which a voice could start. `qbrt_plat_audio_live` says 0, the voices started between two waits are summed as before, and the sums that the sound oracle compares with qb64pe (ADR-1339) are made by the same code as before.
- **Headless, `realtime`.** Each queue counts down against the clock, all from the same instant. `QBRT_AUDIO_WAV` puts a voice's frames where they are heard, adding them to what the file holds there. Silence while nothing plays is not written, as before.
- **SDL2.** A callback adds the queues up; `SDL_QueueAudio` cannot mix into what it holds. The program's side makes a block of frames, then links it to its queue under `SDL_LockAudioDevice`; the voices of one statement are linked under one lock. The callback moves blocks that are used up to a list, which the program's side frees at its next audio call. The callback neither allocates, frees, prints nor waits for anything but the lock that SDL holds around it, and the lock is held for a few pointers at a time, never for a copy. `_SNDRAWLEN` is the raw queue's frames that the callback has not read, which is what `SDL_GetQueuedAudioSize` counted. While no voice plays, raw samples are copied, not added to zeros, so that a negative zero stays one, as with `SDL_QueueAudio`. The calls used are all in SDL 2.0.0. The callback runs on SDL's audio thread and calls nothing of SDL's; it and `voices_read`, which it calls, are the only functions of the backend's host side that do not run on the host thread (ADR-1222). `scripts/host-test.sh --sdl2` fails when any other does, also one called from the callback.
- **The page.** Each block is an `AudioBufferSourceNode` placed at the end of its own voice, and the browser adds the voices up. Its audio thread plays what is scheduled while the program computes, so neither JSPI nor Asyncify matters, and no worklet is needed. Voices that start together are all prepared first and then started in one go, at one moment that lies 10 ms and two of the device's buffers ahead, so that the audio thread does not pass it before the last of them is started. The page reckons the time since a step of the program began itself: a browser may hold `currentTime` still while a script runs, and a note that is being played would then be taken for one that is not due. Every block starts on a whole frame, since at a part of one Chrome reckons a last sample beyond the block's own, up to 2.8 times as loud, which clicks. A voice that starts alone gets no time ahead, which would delay every sound by some 30 ms; so it can begin a few milliseconds late (2 of 200 pairs of notes), and its next block ends it, or the two notes would be heard together for as long. The sources do not pile up: a block that is not due for 0.1 s and is shorter than twice the next one of its voice is taken back and joined with it, which leaves a number of waiting sources that grows with the logarithm of the sound queued. `_SNDRAW` blocks are not joined; how they start is below.
- **Libretro.** `retro_run` adds the queues up for each frame of 800 samples.

### Raw samples in the page: 12.5 ms ahead

A stream of `_SNDRAW` that starts from silence is started 12.5 ms ahead (#879). Without that, 6 of 1000 first blocks began late, by 128 frames or more, and were played over the start of the next one: a sine at 0.5 reached 0.644, with a step of 0.525 from one frame to the next where 0.031 is usual, which clicks.

- **Why not only end the late block where the next one begins**, as for a voice: the blocks of a stream are one wave, so what is cut off leaves a step, of 0.68 to 0.92 in the same test. With the time ahead, 0 of 2000 began late. The cut stays for a start that is late all the same, on a slower device for example.
- **Why `SOUND` and `PLAY` differ.** A voice's next block is another note with a wave of its own, so to end the late one there takes nothing from it but a few milliseconds of its end. These sounds also answer a key or an event, where a delay is noticed; a stream is delayed once, at its start.
- **`_SNDRAWLEN` does not count the time ahead.** It is the end of the queue minus the later of now and the start of the stream: never more than was queued, level until the stream begins, 0 when its last block has ended. A program that fills up to a limit holds as much sound as before.
- **A stream that runs dry again and again** gets the time ahead at each new start. Filled up to 0.1 s once a frame, for 200 frames of 130 ms, it is silent for 6.43 s, as before (6.44 s): what starts later also ends later. With frames of 105 ms there are 118 interruptions instead of 212, and 2.5 s of silence instead of 1.9 s. SSS with a tenth of the CPU, 60 s: 314 interruptions and 11.7 s, before 319 and 11.4 s; 0 instead of 5 first blocks heard over the next.
- **A program that waits by time loses the end.** One that waits with `_DELAY` for the length of its samples and then ends typically loses the last 13 ms (583 frames in 10 of 12 runs, where it lost 32 before); one that waits for `_SNDRAWLEN` to reach 0 is heard to the last sample.
- **A recording that lacks the first 2 ms** of a stream has lost them in the measuring: Chrome's audio thread now and then repeats its frame number, and a recording laid out by that number writes over them.
- **After a pause of the page**, its script held up for 2 s, its timers held to one a second, or the sound output suspended and resumed, no block began late (11 starts, before and after). These stand for a tab in the background, which was not itself measured.

### The other way considered

Handing on at the poll points, and taking back what the device has not played to mix a new voice into it, keeps `SDL_QueueAudio`. Every backend needs the taking back, which costs about as much as a queue for each voice; a loop that only computes stays silent; and each new kind of wait has to remember the call, which is how #846 came about.

## How it is tested

- **What is played, against qb64pe.** `scripts/sound-oracle.sh` compares the 72 sums with `QBRT_AUDIO_DRAIN=never`, as before. With `--device` (run by `scripts/sdl2-audio-test.sh` on x86-64 Linux) the same 72 programs play through the callback into SDL's disk driver, and what the device played has qb64pe's sums too.
- **That it goes on** (`scripts/sound-live-test.sh`, headless in `make sound-test`, sdl2 in `scripts/sdl2-audio-test.sh`; straight through and host-driven): a tune is heard while the program waits in `LINE INPUT` or at END, loops on `INKEY$`, `TIMER` or `_DISPLAY` without `_LIMIT`, or computes; and a second voice, started after an answered question, a loop on `INKEY$` or a computing loop, is heard with the tune, as are the samples of `_SNDRAW` after an answered question.
- **The callback** (`runtime/tests/audio_stress.bas`, thread sanitizer): four voices, raw samples and stretches in which the program calls nothing of SDL's. With the lock taken out the sanitizer reports races; with it, none.
- **The page** (`scripts/web-test-sound.mjs`, both builds), recorded on the audio thread: the voices of 20 `SOUND RESUME` start on one frame each; a tune and a second voice play while the program computes, and two notes on one voice follow each other without overlapping, also when the first begins 20 ms late, and so do the blocks of `_SNDRAW`; the first of these is started ahead, by more than one step of the clock, and `_SNDRAWLEN` does not count that time; every block starts on a whole frame; 4000 short sounds leave few sources waiting; nothing is heard after the end; loaded again, the page has no sound output before the user's gesture and one that is heard after it, which is gone after a further reload. How long the program computes is measured by the program itself, so the check does not depend on the machine's speed. It runs with Chrome's own clock and with a `currentTime` that stands still while a script runs, in a page that takes 20 ms to make each block of the pairs; both faults show there when the code is without its remedy. The time ahead is measured from the reading of `currentTime` that the page itself had. Chrome's clock goes on by what fills a buffer of the device, in blocks of 128 frames: here 441 frames at 44100 Hz, so up to 512 at once. When it did so between that reading and the start, a second reading left 39 of the 551 frames: the start was still ahead (#948). The check also holds the page up until the clock has passed the start. So slow work of the page's own between the two does not fail it: the time left at the start is printed, not checked.
- **Libretro** (`runtime/tests/libretro/voices.bas`): the length of the audio that a run gives the frontend, and where the second voice is in it.

Not checked:

- **How it sounds on a Vita, a Switch or a Wii U.** CI only builds these.
- **Firefox and Safari.** The page was measured in headless Chrome only.
- **That Stop silences the device.** Stop removes the program's frame, and `scripts/web-run-test.mjs` (`stoprun`) checks that Chrome has no sound output of it then, while a tune was playing. Measured in Chrome: the process that ran the program, and with it its AudioContext, is gone within 250 ms, also when the program is stuck in a loop and the frame has a process of its own. No recording of the device was made.

## Limits

- **Libretro, a loop that only computes.** `retro_run` does not return while the program computes without looking at anything, so the frontend gets neither a picture nor sound. `qbooster --watchdog` gives it turns (ADR-1062).
- **Raw samples.** Up to 1024 frames of `_SNDRAW` (21 ms) still wait for the next block or wait (ADR-1057).
- **A program that queues without end.** `PLAY "MB"` and then `SOUND` in a loop without a wait makes notes faster than they are played; the queue grows without bound, as qb64pe's does; `qbooster --qbasic-sound` gives it a limit (ADR-1914).

## Evidence

Measured on the development host (x86-64 Linux, in the dev container), before (with #846) and after.

- A tune of 4 seconds on voice 0, a question answered while it plays, then a sound of 1 second on voice 1: qb64pe plays 189,000 frames, the state before 240,000 (the sound after the tune). With this change the sound is heard within the tune.
- The same with half a second of `_SNDRAW` in place of the sound: qb64pe plays 186,000 frames, the samples within the tune; the state before 216,000, the samples after it; with this change 186,000, the samples within it.
- SSS on the sdl2 backend, 900 frames of level 1 on two CPUs, alone and beside six busy loops on the same two CPUs, two runs each: no silent stretch of 64 frames or more in what the device played, before and after. The queue held at most 100 ms in every run, and at least 57 ms (after) and 68 ms (before) once it had filled.
- SSS's bench script on the sdl2 backend, median of five runs: 2.632 ms a frame before, 2.614 ms after.
- Artillery and Deepcable, two scripted runs each: the same frames and sums before and after. Both use one voice and pace themselves with `_LIMIT`, so neither was silent.
