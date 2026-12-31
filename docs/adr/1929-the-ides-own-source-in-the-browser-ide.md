# ADR-1929: The browser IDE loads its own source on request, builds it and runs the result

- **Status:** Accepted (implemented, #929; running a program in the IDE that was built is open, #930)
- **Date:** 2026-12-31
- **Related:** #929, #930, #708, #785; ADR-1711 (amended: `$EXEICON`, the place of the stand-ins, three more insertions), ADR-1731 (amended: the commands of a program in the frame), ADR-1767, ADR-1067, ADR-1762, ADR-1811, ADR-1916

## Context

CI has had the page build the IDE's own source since ADR-1767 (`scripts/web-ide-self.mjs`). A visitor could not do it: the source is not on the site, and no upstream source is published from this repository.

Established for the pinned version 4.5.0:

- The IDE's build reads 40 files of `source/`, 39 of BASIC and an icon, 2,662,480 bytes in all and about 0.5 MB as they are sent. The rest of that folder is not read.
- The project's host of raw files answers every origin and sends what a commit has, so an address with a commit always gives the same bytes. They are those of the installed release.
- qbooster does not translate the unchanged source, for the keywords of ADR-1711, section 5. With the stand-ins alone, and none of the insertions, it does.
- The IDE goes over the whole program twice before it asks for a build. For its own source that takes 23 to 33 seconds on a CI runner, in which the page neither drew nor heard anything for up to 10 seconds.

## Decision

### Where the files come from

1. The strip of ADR-1916 has a third button, **IDE source**. It opens a box that says what is loaded, from where, how much, what the host sees, what is changed in the build, how long it takes, how much memory it needs and what the result cannot do. **Nothing is requested before Load.**
2. The page fetches the 40 files from `https://raw.githubusercontent.com/QB64-Phoenix-Edition/QB64pe/c8c207fd4553d3bb262eb5f4fcd6327fdaeafd6b/source/`, the commit of the pin. A request has no cookies, no credentials and no referrer. As to every other site, the browser itself sends the network address, the origin of the page, and its own name, version and languages; the box says so.
3. **`tools/web-ide/own-files.mjs` has the path, the size and the SHA-256 of each file**, and not a line of them. A file with another sum is asked for once more past the browser's cache, and so is one that does not come.
4. **All or nothing.** The files are written when all of them are right. After an error, which names the file and the reason, or Stop, the browser has what it had before.

   The box of the page shows how far the load is, with Stop, for as long as it runs. A build or a check of the program takes the box meanwhile and gives it back. A message waits for the end of the load: one that was open when it began, that of a help page or a build that failed, and also the log of the compiler that a person asks the IDE for.
5. This repository, its site, its artifacts and its logs have none of the files. `apps-check.sh` refuses a file with one of the sums in the site under any name, one that is packed for the Builder under its sum, and the folder by its name; `web-unpublished-test.sh` finds one that git tracks, and scripts and workflows that name the folder or the address.

### Where they go

1. Into `/home/web_user/qb64pe-4.5.0/source`: a folder of its own in the one that the browser keeps (ADR-1067), where the IDE's Open lists it.
2. Then the IDE is told to open `qb64pe.bas` as a file of the device is opened (ADR-1916), so it asks about unsaved text first.
3. **What a person has changed is never replaced without a question.** When the files are there and unchanged, the button opens them at once. When some were changed, the box names them and has Open and Load the originals. The originals then take the place, and each changed file stays beside it as `NAME-copyN.EXT`. That happens when the IDE opens the program, after its question about unsaved text: with Cancel all files stay as they were. Missing files are loaded again and changed ones stay.

### The build

1. The source in that folder is built with the stand-ins of `tools/web-ide/standins.mjs`, the list that the page itself was built with, and with the empty procedure that some of them call. They are put into the copy that the Builder gets. **The person's files stay as they were loaded**, and no line moves, so the line of an error is right. The page knows the source, also under another name, by the folder and by `ide/ide_methods.bas`, which it takes in. Any other program that a person saves there is built as it is.
2. The insertions of ADR-1711 are not in it: they connect the IDE with a page around it, which this one does not have.
3. A file named by `$EXEICON` goes to the Builder like one of `$EMBED` (#785).

### Before the build

1. **Progress.** At every line, those of included files too, an insertion looks at the clock, and at most ten times a second it asks whether to go on, and says which file and line it is at. When a program is to be made and this has taken half a second, the page's box shows it, with Stop. Nothing waits by a timer for that: the look at the clock (`TIMER`) gives the page a turn when one is due, as in every program, in which it draws and hears. So the check also goes on at its pace in a tab that is not in front, where a browser lets the timers of a page end once a second at most.
2. **Stop.** The IDE then ends its pass with the message "Stopped" at the line where it was. The next F5 begins again, by the way the IDE takes when an included file was changed. A key pressed before Stop starts nothing, the rule of ADR-1711, section 2; that includes one that the IDE has not read yet, which came in one moment with Stop, as after a moment in which the page was busy. This needs two insertions at one line in a certain order: those of one line stay in the order of `source.json`.
3. This holds for every large program, not only for this one.

### The IDE that was built

1. It runs in the frame of ADR-1731, with the files that it reads beside itself: those of the install that the site has anyway, the settings as they were when the page started, and the answer to its first command.
2. **It cannot build.** It has no compiler and no file of the outer IDE. The frame tells the page the commands of this program, which have no effect. At `make` the bar over it says that an IDE inside the IDE cannot run programs, and to press Stop and use the one around it. A working Run in there is #930.
3. Editing, the check of the syntax and the layout work.

### Memory

A tool that runs out of memory ends the build with a message that says so, and the IDE has its text; the next F5 builds again. A frame that gets no memory ends with such a message in the bar. When the browser drops the whole page, the next visit offers the text that was not saved (ADR-1762), and the files are in the browser.

## Alternatives

- **The source on our site.** Nothing of it is committed or published by this project (ADR-1767).
- **The release archive.** One request of a much larger file, in a format that a browser does not unpack.
- **The tag in the address** instead of the commit. A tag can move.
- **The insertions in it, too.** The files would no longer be the original ones, or the built program would differ from them without a word.

## Verification

- `scripts/web-ide-own-test.mjs` (`make test`), without a browser: the requests and what they carry, a host that is not there, says nothing or sends something else, Stop, changed and missing files, what is built, and each stand-in. `scripts/web-ide-panel-test.mjs`: what shares the page's box with a load, that no message is lost then and that the load has its Stop.
- The check `stopkeys`: Stop in an included file after F5 and F11 pressed more than once, with F5 and F11 in one moment with it, and in the check after a change. The check `hidden`, in both browsers: a page that is really hidden, whose timers of 10 ms take a second, gets to the build of 30,000 lines as fast as one that is seen.
- The check `own` of `scripts/web-ide-test.mjs`, in Chrome (job `web-ide`) and Firefox (job `web-firefox`), with a server of another origin in place of the host, which serves the installed copy: all of the above in the page, an edited menu that the built IDE then shows, Stop before the build, no memory in the build, the message at F5 inside, and the text after the loss of the page. No check asks the real host.

Measured by that check in CI (runs 52891180506 and 52894646335; GitHub's runners, so a guide for a desktop computer only):

| | Chrome | Firefox |
|---|---|---|
| from Load until the program is on the screen, the files from a stand-in on the same machine | 1.8, 2.4 s | 2.0, 2.0 s |
| the IDE's check of the program, after Run | 14, 23 s | 20, 18 s |
| the build | 9.6, 10.9 s | 8.3, 7.4 s |
| the IDE inside is on the screen after | 0.3, 0.4 s | 0.2, 0.2 s |
| longest time without a sign of progress | 0.4, 0.6 s | 0.5, 0.5 s |
| longest time without an answer of the page | 0.4, 0.4 s | 0.4, 0.3 s |
| memory of the browser, all its processes, at most: before the build | 569, 586 MB | 1247, 1402 MB |
| in the build | 1031, 998 MB | 2179, 1577 MB |
| with the IDE inside | 1155, 1036 MB | 1392, 1388 MB |

The largest tool has 234 MB in both. No phone was measured.

## Consequences

- A visit depends on the other project's host for this one thing, and says so when it does not answer.
- When the pin moves (ADR-1711, section 7), the commit, the version in the folder's name and the 40 sums move with it. The folder of the old version stays in a visitor's browser.
- The third insertion's place is the IDE's loop over the lines, which every program goes through. It costs a look at the clock for each line, which a person does not notice. From F5 to the build, on one machine of CI, medians of 25 in two rounds, without the insertion and with it (run 52892297278):

  | | Chrome, without | with | Firefox, without | with |
  |---|---|---|---|---|
  | REVOLUTION, 616 lines | 1916, 1922 ms | 1931, 1942 ms | 1076 ms (one round) | 1089, 1116 ms |
  | 5000 lines of `x = x + 1` | 1074, 1087 ms | 1092, 1092 ms | 556, 536 ms | 540, 547 ms |
  | the same in an included file | 986, 1021 ms | 1008, 1028 ms | 553, 552 ms | 554, 539 ms |
- **The IDE does not wait for the page in it.** The first form waited by a timer at each question, 10 ms or more ten times a second, and in a hidden tab, where such a timer ends once a second, at almost every line.
