# ADR-1914: `qbooster --qbasic-sound`: after MB a queue of limited size, as in a DOS build

- **Status:** Accepted
- **Date:** 2026-12-30
- **Related:** #914, #899, ADR-1339, ADR-1550, ADR-1622

## Context

After `PLAY "MB"`, qb64pe puts every `SOUND` and `PLAY` into a queue without a limit and returns at once (`AwaitPlaybackCompletion` in `audio.cpp`); so does qbooster (ADR-1339). Programs written for DOS met a queue of limited size, which held them up while it was full, and some pace their animations by `SOUND 32000` beside music in the background. Under qb64pe's rule such an animation runs without a pause.

qb64pe is no oracle here, so a DOS build of such a program, REVOLUTION (#899), made with Microsoft BASIC 7.1, was measured in an emulator (DOSBox 0.74-3, the PC speaker), from the emulator's own video of 70 pictures a second and the sound in it. The compiler is known from the name that it wrote into the build's object file, "Microsoft BASIC Compiler 7.1", which is not published. QuickBASIC and the QBasic interpreter were not measured. The build has all 30 questions of the source and its other strings, the tune included; in one question, on James Watt, the characters of the gap differ. Its numbers cannot be compared that way, but the pace fits them.

What was measured:

- After `MB` one queue takes what `SOUND` and `PLAY` make. A statement returns when what it made is in the queue, and waits while 38 entries stand behind the one that sounds.
- A `SOUND` is one entry, an inaudible one too. A note played as `MN`, the default, is two, its sound and its rest.
- So the title, a tune of 27 notes and then 50 times `SOUND 32000, 1`, stands still until the eighth note ends, grows two steps with each note and then one with each tick, and is over 7.2 s after the tune began; the tune has no gap. YOU WON, with .75 ticks, takes 7.1 s. A march, five `SOUND`s of 2, 1.5, 6, 2 and 1.5 ticks, does not wait in an idle queue: its five pictures come within .03 to .07 s, and its sounds last .7 s from then.
- **The size is not an estimate.** The 102 times at which `PLAY` and the 50 `SOUND`s returned in these two loops are within .04 s of a queue of 38 entries; with 37 or 39 some are wrong by more than .35 s. `SOUND`s alone give 38 too. Of twelve marches .17 s apart, ten were not held up. In the eleventh, the 52nd entry got into the queue at 4.89 s of the video, when the 14th began to sound, the 53rd at 5.01 s, with the 15th, and the 55th at 5.21 s, with the 17th.
- At 3000, 8000 and 20000 cycles of the emulated processor the title and the marches keep the same pace. YOU WON was measured at 8000.
- Notes and ticks of the build are about 3 % longer than those of qb64pe (a tick .057 s, not .055 s).

Before `MB`, in the opening, where `MF` is in force, each `SOUND` returned when the one before it began to sound: the pictures come one `SOUND` ahead. That is a difference of `MF` from qb64pe, not one of the queue after `MB`, and the flag leaves it out.

Not shown by this program, so not known: how many entries `ML`, `MS` and rests by `P` take, what `MF` does while the queue still has entries, and what `PLAY(n)` counts.

## Decision

- **A flag of the compiler, `--qbasic-sound`.** The program sets `qbrt_qbasic_sound` as its first act, so the flag needs no environment and holds in every backend. Without it the generated C, the sound and the waits are those of qb64pe, as before. A wrong spelling is a usage error, as for the other flags.
- **It changes one thing.** After `MB`, `SOUND` and `PLAY` return when at most 38 entries wait behind the one that sounds. The wait is that of `_DELAY`, so frames, the events of a page and Stop go on. The samples are the same with and without the flag: notes and ticks keep qb64pe's length.
- **It is no QBasic mode.** Another difference that is measured later gets a flag of its own.
- **What was not measured** follows the plainest reading: an entry for a note without a rest (`ML`) and for a rest, two for `MS`. `MF` keeps qb64pe's rule: the next `SOUND` or `PLAY` holds the program until the queue has ended, less 5 % and .25 s. `PLAY(n)` stays qb64pe's, in seconds. What DOS programs could not use keeps to qb64pe as well: each voice has a queue of its own, `SOUND WAIT` collects without a limit, and a `PLAY` with strings for several voices, which pauses the voices and lets them go together, never waits itself; the next `SOUND` or `PLAY` for one voice then waits for that voice's queue.
- **Pages.** `scripts/web-build.sh --qbasic-sound`; an app of `apps/apps.json` has `"qbasic_sound": true` for it. The browser IDE compiles without the flag.

## Consequences

- An animation of a few `SOUND`s in an idle queue still runs without a pause, as in the DOS build: the flag gives the pace of that build, not a pause for each `SOUND`.
- There is no blessed case, since qb64pe has no such rule; the times read from the video are in `runtime/tests/qbasic_sound.bas`.

## Evidence

- `runtime/tests/qbasic_sound.bas`, natively by `scripts/headless-output-test.sh` and in the page, both builds, by `scripts/web-test.sh` (`web-test.mjs --check qbasicsound`): 39 entries fit and one more waits. In each of the two loops, at the 51 returns of `PLAY` and `SOUND`, 38 entries at most wait by the program's own queue, and at times 38 do, however late the machine wakes the program; a queue of 37 or 39 fails. By the clock, none of the 51 times, made 3 % longer, is more than .1 s before the measured one, and none a second after it. Also a `PLAY` of 60 notes with an error, whose entries are dropped with its notes, and `MF`.
- In the page the two tunes are recorded on the audio thread, each in one piece. Headless, the WAV files with and without the flag are equal, and the generated C differs in one line.
- `scripts/sound-oracle.sh`: every sound case is unchanged. The C of all 1026 cases of `conformance/` and `conformance/sound/` is the same as that of the compiler before this change. `scripts/apps-check-test.sh`: the manifest's field.
