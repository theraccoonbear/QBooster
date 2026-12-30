# ADR-1899: REVOLUTION, a quiz of about 1995, is an oracle program by an instrumented copy and a gallery app

- **Status:** Accepted
- **Date:** 2026-12-30
- **Related:** #899, ADR-1550, ADR-1597, ADR-1629 (its helper gains `QBAsk`), ADR-1638, ADR-1639, ADR-1654, ADR-1779 (capitals), ADR-1839

## Context

`apps/revolution/REVOLUTI.BAS` is a quiz about the American Revolutionary War, written about 1995 by Don Smith and published here under the MIT licence (`apps/revolution/LICENSE`). It is one file of 614 lines (sha256 `6a42a6f667252d81260fe53e6e125848ec53c9f12c4733d40c8886e2a37bb6d7`) and stays as it is, byte for byte, with its spelling and its answers. It draws everything with `DRAW` and `X` + `VARPTR$`, paces itself by `SOUND 32000`, asks with `INPUT` and `INPUT$` on SCREEN 13 and seeds its random numbers from the clock three times. It has no test hooks, unlike the other programs of this repository (ADR-1638, ADR-1639).

## Decision

- **Where it is.** An in-repo app and oracle program, but built for the oracle from an instrumented copy, as the pinned ones are: `scripts/oracle-programs.sh` takes an `instrument.sed` for an in-repo program too. The page is built from the file itself, and the entry `unmodified` compiles it with both compilers.
- **Repeatable runs.** The copy has `RANDOMIZE 7` for each `RANDOMIZE TIMER`. Nothing else in the program is chance or clock.
- **Every step of every animation is compared.** Each wait is a `SOUND 32000`; before each one the copy calls `QBKey$`, which hashes the screen (ADR-1839).
- **Typed answers are typed.** `INPUT` and `INPUT$` stay in the copy. Before each, `QBAsk` of `frames-helper.bas` saves the screen and makes a file `askN`; the entry's input script (`ENTRY.input.txt`, the field that ADR-1629 has for END's key) waits for it and types, with Caps Lock as the program asks. The two loops that run until `INKEY$` gives a key get it by call number.
- **Entries.** `win` (level A, ten right answers, the circles for more than one pass, YOU WON, the rank), `lose` (41 wrong answers, the march to the city, 100 times INVASION) and `leave` (a level that is none, a right answer, one in small letters, E): 1068 screens.
- **Ten screens that differ on purpose.** qb64pe draws a string named by `VARPTR$` with the length of an earlier, longer value (ADR-1597). Of the 1068 screens this changes ten, found by comparing the copies without the lines below:
  - one in the opening of each run (poll 73): `"TA0"` after `"TA360"` is drawn as `TA060`, turned by 60 degrees. It is the same screen in all three runs, so it counts three times in the lists;
  - the first nine of YOU WON (polls 361 to 369 of `win`): `"S1"` to `"S9"` after `"S50"` are drawn as `S10` to `S90`, and the first also turned by 60 degrees.

  That this is all: with these strings written out as qb64pe reads them, qbooster gave every one of qb64pe's hashes. qbooster draws what the string holds and goes on doing so. For the comparison the copy writes the numbers with leading zeros, so that no value is shorter than the one before, as the cases of ADR-1597 avoid the sequence; qbooster's own screens are the same with and without them. The sequence itself is checked by `runtime/tests/play_varptr.bas`.
- **Sound.** `conformance/sound/revolution_tune.bas` has the tune, waits, the steps of the march and the scale of INVASION: 417862 frames, equal to qb64pe's.
- **Gallery.** The manifest entry has a `credit` without a commit, since the source is here: the card and `credits.html` name the author and link the file. An entry may have a `picture` (`file`, `alt`), which its card shows; the site keeps it as `apps/NAME/picture.png`. This one is a screen of the run `lose`.
- **Phones.** The program compares with capital letters. The page's config has `"touch": { "keyboard": { "capitals": true } }` (ADR-1779): the phone's keyboard is asked for capitals, and a letter that it gives small is typed as a capital one all the same. A real keyboard is not changed: there Caps Lock does what the program says.

## Consequences

- A change of any file in `apps/revolution/` needs a re-bless; the picture is therefore in `apps/gallery/pictures/`.
- In the page, as in qb64pe, the waits of a title are not heard and not waited for while the tune plays: with `MB` the `SOUND` statements join its queue, so these letters grow at once.

## Evidence

- `scripts/dev.sh scripts/oracle-programs.sh --check revolution`, `make oracle-test`, `scripts/sound-oracle.sh revolution_tune`.
- `scripts/web-test.mjs --check revolution` (`scripts/web-test-revolution.mjs`, in `scripts/web-site-test.sh`, both builds, with a computer's keys and on a phone): the opening's 180.5 ticks of `SOUND 32000` take their 9.9 s and nothing is heard; the tune is; a wrong answer brings a Redcoat; E ends the program, on a phone typed small. Without the setting the phone's check fails.
- `scripts/browser-keyboard-test.sh`, `scripts/apps-check-test.sh`.
