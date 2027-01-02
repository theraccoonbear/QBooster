# ADR-1930: The page builds and shows the programs of an IDE that was built from its own source

- **Status:** Accepted (implemented, #930)
- **Date:** 2026-12-31
- **Related:** #930, #929, #708; ADR-1929 (amended: insertions in what is built, Run inside), ADR-1731 (amended: a frame that may ask for two things, objects that a build leaves alone), ADR-1711, ADR-1767, ADR-1811

## Context

A visitor can load the IDE's own source, build it and use the result in a frame (ADR-1929). That IDE edits and checks a program. It could not run one: it did not hand its text over, and the frame has an origin of its own and reaches neither the compiler nor the page (ADR-1731), which is not to change.

"The outer IDE" is the one that the page starts with, "the IDE inside" the one that was built in it and runs in a frame.

## Decision

### 1. The IDE inside hands over its text as the outer one does

1. Four insertions of ADR-1711 go into the build of the IDE's own source: the variables, the text in the editor before `make`, and the two that take up an error with its line and "the same text may give a program the next time". (Amended by ADR-1701: a fifth, the sign that the IDE waits for a key in the editor, by which its columns and rows follow its window. Run does not need it, so it is optional.) They go into the copy that the Builder gets, like the stand-ins. The box over the button IDE source says so.
2. **A person may have changed that source**, and its editor writes each line in a layout of its own: of the 25,771 lines of the main file 13,640 were not the same bytes afterwards. So a place is known by a fingerprint of the one or two lines above it, without spaces and in lower case (`tools/web-ide/own-places.mjs`). Without spaces and case, no line of that file was another one than before, and each of its places was found again. `own-places.mjs` holds no line of the source, and each build of the page compares it with the pinned source.
3. **When one place is gone or there twice**, none of the insertions is made. The IDE is built, and Run in it says which place of which file it was. Only the place of an optional insertion (`"optional"` in `source.json`) may be missing: that one is left out, the others are made, and nothing is said, as Run works. **When two places of a file have changed their order**, nothing is built and the page says which two: a variable would be used above its `DIM SHARED`.
4. Lines that were added are taken off the numbers in QBooster's messages about the IDE's own source.

### 2. Who answers a command

1. The page sends the frame a script with the module, `tools/web-ide/commands.mjs`, as it sends the kit's glue. It serves the commands of the IDE inside on the files of the frame: `pwd`, `chmod`, `command -v`, `make` and the start of a built program. All other commands have no effect, as before.
2. For `make` and a start it asks the page. **These are the only two requests there are** (`tools/web-ide/inside.mjs`): *build*, with the program's path and the bytes of its files, and *start*, with the number of the last program built and its arguments. The answer has the status, and after a build that failed the error with its line.
3. The page takes a request only in this form. It drops everything else without an answer, and also a request while another one is under way. Paths are absolute and plain. A build with more than 64 files or 4 MB, or with a file in a folder of the Builder's tools, and a start with more than 100 arguments or one of more than 10,000 characters, have the form and are refused with a message, since the IDE inside waits for an answer.

### 3. Build and display

1. **The page's one Builder** makes the program. The objects that it keeps stay those of the outer program: a small program inside would else throw away the 32 parts of the IDE. A Builder of its own for the IDE inside would load the compiler again (below).
2. The files go to the translator's worker for that one run. **Nothing that comes from a frame is written to a file of the page.**
3. **The program runs in a second frame that the page makes**, over the first and not in it, with the same sandbox and an origin of its own. It gets no script for commands, so nothing in it can ask for anything. Neither frame reaches the other, or the page.

### 4. Stop

1. **It ends the topmost thing only**: a build, then the program, then the IDE inside. The bar over the frame says at each of these what Stop will end. For 0.8 s after a build or a program has gone, Stop does not end the IDE inside: the second press of a double click was for what has gone.
2. While a program or a build is under way the IDE inside waits in its `SHELL`. It gets no keys, and those that are pressed during a build are for nobody. Its timers go on at full speed in both browsers.
3. A program that has ended by itself is left with a key. The IDE inside gets the keyboard when that key is up.
4. After Stop in a build, and after one that had no memory, F5 builds again without a change of the text.
5. The files of the IDE inside are in the memory of its frame and are gone with it. The bar and the box say so.

### 5. A program that only looks like an IDE

The page cannot tell a changed IDE from an imitation, so nothing rests on it.

1. Only a program from the folder of the IDE's source that takes in its `ide/ide_methods.bas` gets the script, and its requests are refused when the places of section 1 are not there.
2. What it can get is a build of a text that it has itself, shown in a sandbox like its own. No answer has anything of the person's.
3. **One key or click in the IDE inside allows one build**, or one more start of the same program; the first start after a build needs none of its own. A press on the page, on Stop too, allows nothing and takes back what was allowed, so nothing starts by itself after Stop, and two presses of it end any such program. Two things have to be so:
   - The frame has said that there was a key or a click in it. The browser tells the page nothing of these, so `program.js` listens for them. What it says counts only while nothing is over the IDE inside.
   - The browser says that there was one just before (`navigator.userActivation.isActive`). It counts one in a frame for the page too, and one on the page as well, and does not say which it was. This alone would let a press on Stop start the next build.
4. When a build or a start is refused for this, the bar says so and that F5 once more starts it at once. That can happen to a person whose program is so large that the check before the build takes longer than a key counts, which is 5.0 s in Chrome and in Firefox, measured in CI.
5. **What the frame says could be made up** by a program that got hold of the script in its frame. BASIC has no way to that: `DECLARE LIBRARY` takes only the functions of a list (ADR-1048, ADR-1592). It would gain builds within 5 s of any press, on Stop too, and could then only be ended by leaving the page; it would still reach nothing.
6. What else remains: such a program can use any key in it for one build. It costs the time and the memory of that build, which Stop ends, and shows nothing that the program could not have drawn itself.

### 6. One level

The page does not build a program from inside that takes in a file `ide/ide_methods.bas`, and says: "An IDE inside the IDE inside is not built. Build it in the outer IDE." Whatever else is built inside has no way to ask, so there is no deeper level.

## Alternatives

- **The compiler in the frame.** It would have to load everything again and could keep nothing, since it has no storage.
- **The frame's requests served as commands**, with the page parsing them. The page would take in the text of a shell command from an unknown program. Two requests with a form can be checked in full.
- **A second button that ends the IDE inside with all that is over it.** Not needed when nothing starts by itself after Stop.
- **A button in the bar that allows a build**, in place of the key. One more press for every program, against a case that needs a very long program.
- **The second frame in the first.** The page would not see it, and could not stop it alone.
- **Insertions by line number**, only for an unchanged source. Changing that source is what it is loaded for.

## Not in it

File lists in the dialogs of the IDE inside, progress and Stop while it checks a program, Open from this device and Download for its files, and its help.

## Verification

- `scripts/web-ide-own-test.mjs` (`make test`), without a browser: the places in another layout, moved, changed and there twice; the numbers of lines; each form of a request that is refused; the limits; one request at a time; one key for one build, and none on the page; each kind of failure; the commands in the frame.
- The check `own` of `scripts/web-ide-test.mjs`, in Chrome and Firefox: programs typed in the IDE inside run; Stop and the bar at each level; an error with its line; an included file; a program in a loop; Stop in a build, no memory for it, a build without a key, and F5 after each; a double click on Stop; a program that asks again at once after each answer; malformed requests; the sandbox of both frames; twenty programs in a row with the memory after each; and at the end every file of the outer IDE and its unsaved text as they were.
- The check `lookalike`, in both: an imitation in the folder and a program elsewhere, and a source with two places in another order.

## Measured

In CI, all processes of the browser together, in MB:

| | Chrome | Firefox |
|---|---|---|
| the IDE inside, idle | 846 | 1343 |
| a small program inside: build, then running | 880, 866 | 1355, 1371 |
| a second Builder in place of the page's one: at most, afterwards | 1165, 983 | 1837, 1655 |
| the whole check, at most (over several runs) | up to 1.3 GB | up to 2.4 GB |
| before the first of 80 programs in a row | 939 | 1315 |
| after 20, 40, 60, 80 | 943, 949, 950, 953 | 1330, 1360, 1392, 1360 |
| the most after any of them | 959 | 1517 |
| after 60 s in which nothing was done | 867 | 1303 |

**Programs in a row do not add up.** Both browsers have less after the pause than before the first program. Firefox goes up by about 1 MB with each and gives it back in steps, once from 1406 to 1350. Eighty empty frames, made and removed without a program, went up in the same way, by 11 MB in Chrome and 24 MB in Firefox between the fifth and the last. The check in CI runs 20 and reports the memory after each; it sets no limit, since the figures of one run differ by more than a program adds.
