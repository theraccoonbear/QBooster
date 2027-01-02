# ADR-1762: The page of the browser IDE keeps the text that is not saved, and the IDE's own question gives it back

- **Status:** Accepted (implemented, #762)
- **Date:** 2026-12-30
- **Related:** #762, #714, #745, #708; ADR-1711 (amended: four more insertions), ADR-1067, ADR-1511, ADR-1767

## Context

The text of the editor was only in the memory of the page (ADR-1711). A reload, a crash, or a phone's browser that throws a page in the background away lost what was not saved to a file. The page asks before it is left, but the last two ask nobody.

Read in the QB64-PE 4.5.0 source (`source/ide/ide_methods.bas`, **I**):

- After each change the IDE writes the whole text, with the cursor, the selection and the bookmarks, as a new entry to `settings/undo.bin` (I:1249-1357), and at the first change of a session the empty file `settings/autosave.bin` (I:1365-1368), which Exit deletes.
- When `autosave.bin` is there at the start, the IDE asks "Recover program from auto-saved backup?" and on Yes loads the newest entry (I:542-567). It does not know the program's name or folder then.
- After an Undo the newest entry is the undone text. The entry on the screen is at `ideundopos`, a variable.
- Both files are in the page's memory only.

## Decision

### The IDE says what is unsaved, the page keeps it, the IDE asks

1. **Four insertions**, in the form of ADR-1711, section 3. After each change (I:1372) and at Exit (I:6505) the IDE tells the page, by a `SHELL` command of our own, whether there is unsaved text, with `ideundopos`, the folder and the name, or, when all is saved, the folder and the name alone, for Download (ADR-1916); and after a save (I:12778), to which file. After the answer Yes (I:545) it takes the folder and the name back.
2. **The page** (`tools/web-ide/unsaved.mjs`) copies the entry at that place at once, since the IDE can write over it later. A text of nothing but spaces, tabs and empty lines counts as an empty one: it is not kept, and the last text before it stays (#901, "What is deleted").
3. **At the next visit** the page writes an `undo.bin` with that one entry, and `autosave.bin`, before the IDE looks for them: during its first command, `pwd`. So the question, the cursor and the bookmarks are the IDE's own. The text comes back as unsaved.

### The rules of the records

They hold after every event, in every order of events and with any number of pages; `scripts/web-ide-unsaved-test.mjs` checks them after each step of random orders, with one to three pages, with and without locks.

1. **A record is deleted only when** its text
   - is in a file that the browser has stored; or
   - was refused by the person: No to the question whether to save, Delete in the page's box, or No to the recovery and then Close of the box; or
   - has a newer one from the page that deletes it, in such a file or in a record that is stored in the same transaction; after a recovery the older record is another page's. A newer text that is empty does not count. The version of a save that the browser did not store gives way only to a newer save.
2. **Only the page that made a record writes its text.** A recovered text gets a new record from the page that recovered it, and a page that is shown again after it was left makes new records for its text.
3. **A page deletes a record of another page only** when a lock tells it that no open page has it, or the person presses Delete.
4. **The unsaved text of an open page is on its way to a record a second later**, or as soon as the writes before it have ended. It is there when its write has ended, or the page has said that it is not, or the person has deleted it in another. While the database does not answer, the page says nothing about a write that waits. When the text is empty, the last one before it is there in its place.

A text can so be offered once more than needed, but it is not lost.

### Where and how often

- **A database of its own in the browser**, `qbooster:` + the page's directory + `:unsaved`, beside the one of the saved files (`:files`, ADR-1067). So a preview has its own and a new version of the IDE at the same address finds it. Not `/home/web_user`: the tabs share that folder, and the person sees it in the IDE's dialogs. Nothing is sent anywhere.
- **At most one write a second** while the text changes, and at once when the page is hidden or left, whatever write is still under way: the database does them in their order. While the text changes and a write is under way, no other is added: when it has ended, the newest text is stored, so a database that does not answer does not collect copies. A crash loses about the last second. With a slow database it can lose the typing of up to two writes: a text waits for the write under way, and is safe only when its own has ended. A write has the whole text twice (below).

### Several tabs

Each page has its own records and holds a Web Lock on each. The browser lets go of the lock when the tab is gone, however that happens. A tab that starts looks at the records that no tab holds: first its own from before a reload (`sessionStorage` has its number), then the newest. It reads a record again once it has the lock, as the other tab may have changed or deleted it before. The IDE can ask about one; others wait for the next opening. A page that is left gives its locks back, since the browser may keep it for Back; when it is shown again, its text gets a new record, whatever another page did with the one before.

A browser without locks: the text is offered all the same, and the page says that the tabs are not kept apart. The record of a recovered text then stays, since the page that made it may be open, and it is offered again until the person presses Delete. (Browsers have no locks for a page that did not come over HTTPS or from the same machine.)

### A recovery that fails

- **The record stays** until the recovered text is stored in its place, in one transaction.
- **A large result may come late.** Chrome says that a transaction which was ended with `commit()` is complete before it gives a result of 1 MB (#935). The page waits for the result itself. The transactions of the saved files (ADR-1067) are never ended that way: they are complete only after every result was given.
- **The page counts the try** before the IDE gets the text, and takes it back when the page has lived for 10 seconds with it, counted from when the IDE has the text, or was hidden. After two in a row that failed, the IDE starts empty, and the page offers the text itself, in a box: Download and Delete. So a text that ends the page cannot keep a person out of the IDE.

### What a record has

- The name of its format, "QB64-PE 4.5.0, an entry of undo.bin"; the entry; **the plain text beside it**; folder, name, time, and the tries.
- The IDE gets only an entry of the format of its own version whose lengths all fit. Any other record is offered as Download, from the plain text, which needs no knowledge of the format.
- What is stored is data. The folder must be a full path without `..` to a folder that is there, not in `/dev`, `/proc` or the IDE's own `settings` and `internal`, and the name must have no path in it. Else the program has no name, and the IDE asks for one when it is saved. Lines and columns of the cursor, the selection and the bookmarks that are not in the text become 1. All paths are in the page's own file system.

### What is deleted, and when

- **After a save the record goes only when the browser has the file:** it is in a folder that the page keeps, and its write-back has ended without an error. Else the record stays as that of the saved version, whatever is changed, opened or refused later, until its file is stored or a newer version is saved, and the page says that the file is lost with the page and that the text is offered again. What is changed after the save has a record of its own, which names that of the saved version: who recovers the one has the other too. A record whose text is in its file at the next visit is deleted without a question.
- **It goes when another program is opened, with New and at Exit**, after the IDE's own question whether to save. Not so that of an empty editor:
- **When all of the text was cut or deleted, the last text stays until the page stores another one** (#901). Ctrl+A and Delete are one slip away, a cut text can be meant for another place, and only the IDE's Undo or a clipboard has it as long as the page lives. The next text that is not empty takes its place in the same transaction, as it does with a text that was selected and typed over. New, another program, a save of the empty text and Exit leave the record alone: what the person answers to then is a question about an empty text. So one who emptied the editor on purpose and left is asked about the old text at the next visit, and No, Close and the next text end that. That is the price of not losing one that was not meant to go. The text keeps its folder and name. When its file gets another name meanwhile, as when a file of the device with the same name is opened (ADR-1916), it gets that one; when the file is another program's by then, it has no name, so that a save after its recovery asks for one.
- **The answer No deletes nothing at once.** The question comes as the page opens, and a letter typed too early, or Escape, is an answer. So the page then has a box for that text, with Download and Delete. The record goes with Delete, or, once the box is closed, when this page stores its next text.
- A text whose recovery failed goes with Delete only.
- These boxes stay until they are answered, also after a build and a run. On a phone too they leave most of the editor free.
- There is no age limit. The browser deletes it with the data of the site.

### Without storage

A private window keeps the text as long as the browser keeps the window's data. When the browser refuses the storage or has no room, the IDE works on, and the page says that text that is not saved is not kept: once, and again only after a text could be stored in between. A write or a delete that failed is tried again with the next change and when the page is left.

**No answer keeps a person out.** The IDE waits for the page at its first command and after Yes. When the read fails, or takes more than 10 seconds, the IDE starts without a question, and the page says so. It changes and deletes nothing of what it could not read, and an answer that comes later is not used: the next visit that can read it asks, and so does another tab that can, as a page keeps no lock on a record that it failed to read. After Yes the IDE gets the text all the same.

## Alternatives

- **Keeping `settings/` across visits** (ADR-1067's way). It gives the undone text after Undo, asks also after a save, is shared by all tabs, and stores the whole undo history, up to the IDE's limit in megabytes, at each change.
- **A question of the page.** A second dialog for something that the IDE has.
- **The copy made for a compile.** It misses what was typed since the last F5.

## Consequences

- When the pin moves (ADR-1711, section 7), the four places and the form of an entry are read again. If the form has changed, the format's name changes with it, and texts of the version before are offered as Download.
- The page still asks before it is left: the last second may be missing, and what F5 or F11 built is only in the page's memory.
- A program that runs shares nothing with this: its frame has an origin of its own (ADR-1731).
