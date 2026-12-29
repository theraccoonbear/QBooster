# ADR-1622: What SOUND and PLAY start goes on by itself: a queue for each voice in the backend

- **Status:** Accepted
- **Date:** 2026-12-29
- **Related:** #622, #846, #339; ADR-0005, ADR-1057, ADR-1062, ADR-1066, ADR-1069, ADR-1339, ADR-1644

## What a program must hear

1. What `SOUND` or `PLAY` starts is heard at once and goes on, whatever the program does next: it waits, it loops on `INKEY$`, `TIMER` or `_DISPLAY`, or it only computes.
2. A voice started while others play is heard together with them. Its own later notes follow its earlier ones.
3. The voices of one `PLAY`, or of `SOUND WAIT` and `SOUND RESUME`, start on the same frame.
4. `PLAY(n)` and the waits of `MF` give what they gave before.
5. `_SNDRAW` and `_SNDRAWLEN` are unchanged for a program that uses neither `SOUND` nor `PLAY`: the same frames in the same order, the same lengths.
6. When the program ends or is stopped, nothing of it is heard any more.

## Context

qb64pe gives every voice, and the default raw queue, a stream of its own (`RawStream` in `internal/c/parts/audio/audio.cpp`, read): the statement fills the stream under a mutex, and the audio device's thread reads all streams and adds them up. The program has no part in that.

ADR-1339 kept the notes in the runtime's mixer until the program waited or polled, and then handed the sum to the backend. Two faults came of it, measured in #622 and #846: a program that looped on `INKEY$`, `TIMER` or `_DISPLAY`, or computed, was silent for as long as the loop ran; and a voice started after a hand-on was heard behind the sound that the backend held, not with it.

## Decision

- **A queue for each voice, filled by the statement.** `qbrt_plat_push_voices` takes the frames of up to four voices that start together; `SOUND` and `PLAY` call it before they return, and before the wait of `MF`. The runtime computes all frames of a statement inside it, so nothing has to be fed later and no place where a program waits has to remember the sound. `_SNDRAW` keeps its path: blocks of 1024 frames, or what there is at a wait, through `qbrt_plat_push_audio`.
- **`QBRT_AUDIO_DRAIN=never` keeps the mixer.** Nothing plays there, so no moment exists at which a voice could start. `qbrt_plat_audio_live` says 0, the voices started between two waits are summed as before, and the sums that the sound oracle compares with qb64pe (ADR-1339) are made by the same code as before.
- **Headless, `realtime`.** Each queue counts down against the clock, all from the same instant. `QBRT_AUDIO_WAV` puts a voice's frames where they are heard, adding them to what the file holds there. Silence while nothing plays is not written, as before.
- **SDL2.** A callback adds the queues up; `SDL_QueueAudio` cannot mix into what it holds. The program's side makes a block of frames, then links it to its queue under `SDL_LockAudioDevice`; the voices of one statement are linked under one lock. The callback moves blocks that are used up to a list, which the program's side frees at its next audio call. The callback neither allocates, frees, prints nor waits for anything but the lock that SDL holds around it, and the lock is held for a few pointers at a time, never for a copy. `_SNDRAWLEN` is the raw queue's frames that the callback has not read, which is what `SDL_GetQueuedAudioSize` counted. While no voice plays, raw samples are copied, not added to zeros, so that a negative zero stays one, as with `SDL_QueueAudio`. The calls used are all in SDL 2.0.0.
- **The page.** Each block is an `AudioBufferSourceNode` placed at the end of its own voice, and the browser adds the voices up. Its audio thread plays what is scheduled while the program computes, so neither JSPI nor Asyncify matters, and no worklet is needed. Voices that start together get one start time, 10 ms ahead, so that all of them are scheduled before it comes. The sources do not pile up: a block that is not due for 0.1 s and is shorter than twice the next one of its voice is taken back and joined with it, which leaves a number of waiting sources that grows with the logarithm of the sound queued. `_SNDRAW` blocks are not joined.
- **Libretro.** `retro_run` adds the queues up for each frame of 800 samples.

### The other way considered

Handing on at the poll points, and taking back what the device has not played to mix a new voice into it, keeps `SDL_QueueAudio`. Every backend needs the taking back, which costs about as much as a queue for each voice; a loop that only computes stays silent; and each new kind of wait has to remember the call, which is how #846 came about.

## Limits

- **Libretro, a loop that only computes.** `retro_run` does not return while the program computes without looking at anything, so the frontend gets neither a picture nor sound. `qbooster --watchdog` gives it turns (ADR-1062).
- **Raw samples.** Up to 1024 frames of `_SNDRAW` (21 ms) still wait for the next block or wait (ADR-1057).
- **A program that queues without end.** `PLAY "MB"` and then `SOUND` in a loop without a wait makes notes faster than they are played; the queue grows without bound, as qb64pe's does.
