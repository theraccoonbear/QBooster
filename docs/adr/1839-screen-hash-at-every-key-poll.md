# ADR-1839: The graphics oracle programs are compared with qb64pe at every key poll, by a hash of the screen

- **Status:** Accepted
- **Date:** 2026-12-29
- **Related:** #839, ADR-1629 (amended), ADR-1345, ADR-1639, ADR-1638

## Context

ADR-1629 compares the pictures that the frames helper saves at every 15th to 60th key poll: 21 pictures for the 1200 polls of `qtrek/fire`. A difference that lasts a few passes of a game's loop between two pictures is not seen. A picture at every poll would show it, but costs 5 to 10 s and up to 5 MB per entry.

## Decision

- **A hash at every poll.** `QBKey$` of `frames-helper.bas` hashes the page that is shown (`_DISPLAY`) and adds the line `POLL HASH` to `poll-hashes.txt` in the run directory. Hashed are the page's width, height and pixel size, its bytes (32 bits at a time, and the one to three left over one by one), and its colours: 256 of a palette image, 16 of a text screen. The number of the screen mode cannot be asked for; modes differ in these.
- **What the hash guarantees.** It has 32 bits, and the step for each word is `XOR` with the finalizer of MurmurHash3 behind it. Each step is a bijection of the hash's state, so two screens of one size that differ in one 32-bit word only, or in one colour only, always have different hashes. For any other difference there is no guarantee: two such screens have the same hash with a chance of about 1 in 4 billion.
- **One multiplication for each word is not enough.** A product carries only upwards, so a difference in the highest byte of a word stays in the highest bits. With 32-bit FNV-1a over words, screens that differ only in every fourth pixel share about 256 hashes. With the high bits brought down after the multiplication (`h XOR h \ 65536`), pixels 3 and 7 of SCREEN 13 together still give the hash of pixel 5 alone. `conformance/screen_hash.bas` has these screens.
- **A list of its own.** `poll-hashes.txt` is left out of the transcript, where one sha256 of the file would say that something differs and not where. `--bless` keeps the list as `conformance/oracle-programs/NAME/expected/ENTRY.hashes.txt`, with the header of the transcript, and the other modes compare the two lists. An entry whose lists differ does not pass, and the report names the first poll that differs, how many do, and a different number of polls. A list on one side only is a difference too.
- **The pictures stay**, at the calls that `keys.txt` names: a hash cannot be looked at. To see a poll that differs, set `every` in the entry's keys file for a local run of both builds.
- **For every instrumented entry**, at present those of qtrek and Mars-Rescue: 2981 polls in five entries.

## Not covered

- What a window or a page shows in the middle of a pass: the hash is taken at the poll.
- The in-repository programs (Hoverlob, Deepcable), which have replay hooks of their own, and the browser builds. Both are later parts of #839.

## Consequences

- One pixel or one palette colour that differs at one poll fails the entry (`scripts/oracle-programs-test.sh`).
- The hash itself is tested by `conformance/screen_hash.bas`, which includes the helper: 1100 screens that differ in one or two pixels, in the page shown, the size, the mode or a colour all have hashes of their own, and qb64pe and qbooster give the same ones.
- The entries take no longer that can be measured, and the expected lists take 39 KB.
- A change of `frames-helper.bas` or of a pin re-blesses the lists with the transcripts.
