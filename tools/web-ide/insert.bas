
' Appended to the scratch copy of qb64pe.bas for the browser build of the IDE (docs/adr/1711-*.md,
' scripts/web-ide-source.mjs). None of this is QB64-PE's. source.json has the lines that call it.

' Before a compile: the text in the editor, as it is there now, and where it belongs. The page
' (tools/web-ide/shell.mjs) builds from these two files. Nothing of the editor's state changes.
SUB web_ide_source
    DIM web_ide_file AS LONG, web_ide_line AS LONG, web_ide_at AS LONG, web_ide_size AS LONG, web_ide_text AS STRING
    IF idemode = 0 THEN EXIT SUB
    web_ide_file = FREEFILE
    OPEN tmpdir$ + "web-ide.txt" FOR OUTPUT AS #web_ide_file
    ' scripts/apps-check.sh knows the IDE by this text, wherever it is
    PRINT #web_ide_file, "web-ide: this is the QB64-PE IDE"
    PRINT #web_ide_file, idepath$
    PRINT #web_ide_file, ideprogname$
    CLOSE #web_ide_file
    OPEN tmpdir$ + "web-ide.bas" FOR OUTPUT AS #web_ide_file
    CLOSE #web_ide_file
    OPEN tmpdir$ + "web-ide.bas" FOR BINARY AS #web_ide_file
    web_ide_at = 1
    FOR web_ide_line = 1 TO iden
        web_ide_size = CVL(MID$(idet$, web_ide_at, 4))
        web_ide_text = MID$(idet$, web_ide_at + 4, web_ide_size) + CHR$(10)
        PUT #web_ide_file, , web_ide_text
        web_ide_at = web_ide_at + web_ide_size + 8
    NEXT
    CLOSE #web_ide_file
END SUB

' After a compile that left no program: when the page has left an error with a line, takes it as the
' compiler's own and is -1. The file has the line's number and the message.
FUNCTION web_ide_error&
    DIM web_ide_file AS LONG, web_ide_text AS STRING
    IF idemode = 0 OR _FILEEXISTS(tmpdir$ + "web-ide.err") = 0 THEN EXIT FUNCTION
    web_ide_file = FREEFILE
    OPEN tmpdir$ + "web-ide.err" FOR INPUT AS #web_ide_file
    LINE INPUT #web_ide_file, web_ide_text
    ideerrorline = VAL(web_ide_text)
    LINE INPUT #web_ide_file, idemessage$
    CLOSE #web_ide_file
    KILL tmpdir$ + "web-ide.err"
    ' the IDE would show this below the message, but it is of the last line it checked itself
    linefragment = ""
    web_ide_error& = -1
END FUNCTION

' After a compile that left no program: -1 when the page says that the same text may give one the next time: it was
' stopped, a file did not come, there was no memory left or no time, or a tool crashed. The IDE is then ready, and Run
' builds again without a change of the text; after a compile that failed it ignores Run until then.
'
' But not at once: each F5 that was pressed during such a build would start another one. As after a compile that
' failed, Run is ignored while web_ide_queued is not 0, which is until the page says that all of those keys have been
' read (the command web-ide-keys has the status 0), or until the text changes. All other keys do what they always do.
FUNCTION web_ide_again&
    IF idemode = 0 OR _FILEEXISTS(tmpdir$ + "web-ide.again") = 0 THEN EXIT FUNCTION
    KILL tmpdir$ + "web-ide.again"
    web_ide_queued = -1
    web_ide_again& = -1
END FUNCTION

' The text that is not saved (docs/adr/1762-*.md, tools/web-ide/unsaved.mjs). After each change and at Exit: tells
' the page whether there is any, and where the undo file has what is on the screen, which after Undo is not its
' newest entry. An empty text is not worth keeping: idet$ then has 8 bytes. A saved text has its file.
SUB web_ide_keep
    DIM web_ide_said AS LONG
    IF idemode = 0 THEN EXIT SUB
    IF ideunsaved = 1 AND ideundopos <> 0 AND LEN(idet$) > 8 THEN
        web_ide_said = SHELL("web-ide-unsaved" + STR$(ideundopos) + CHR$(10) + idepath$ + CHR$(10) + ideprogname$)
    ELSEIF ideunsaved = 1 THEN
        web_ide_said = SHELL("web-ide-none")
    ELSE
        web_ide_said = SHELL("web-ide-none" + CHR$(10) + idepath$ + CHR$(10) + ideprogname$)
    END IF
END SUB

' After a save: the text is in this file
SUB web_ide_written (web_ide_path$)
    DIM web_ide_said AS LONG
    IF idemode = 0 THEN EXIT SUB
    web_ide_said = SHELL("web-ide-written " + web_ide_path$)
END SUB

' The IDE is about to load its backup, which the page put there: the folder and the name of the program, which the
' backup does not have. The page leaves out what it does not find.
SUB web_ide_recover
    DIM web_ide_file AS LONG, web_ide_said AS LONG, web_ide_text AS STRING
    web_ide_said = SHELL("web-ide-recover " + tmpdir$ + "web-ide.back")
    IF _FILEEXISTS(tmpdir$ + "web-ide.back") = 0 THEN EXIT SUB
    web_ide_file = FREEFILE
    OPEN tmpdir$ + "web-ide.back" FOR INPUT AS #web_ide_file
    LINE INPUT #web_ide_file, web_ide_text
    IF LEN(web_ide_text) THEN idepath$ = web_ide_text
    LINE INPUT #web_ide_file, web_ide_text
    IF LEN(web_ide_text) THEN ideprogname$ = web_ide_text: _TITLE ideprogname$ + " - " + WindowTitle
    CLOSE #web_ide_file
    KILL tmpdir$ + "web-ide.back"
END SUB

' While the IDE waits for a key in the editor: -1 when the page has a file of the person's device to open
' (docs/adr/1916-*.md, tools/web-ide/files.mjs). It is then opened as a file is that was dropped on the window.
' And when the page asks, tells it that the IDE is here (docs/adr/1701-*.md, tools/web-ide/commands.mjs).
FUNCTION web_ide_open&
    DIM web_ide_file AS LONG
    IF web_ide_passing <> 0 AND idecompiling = 0 THEN web_ide_passing = 0: web_ide_file = SHELL("web-ide-passed")
    IF _FILEEXISTS("internal/temp/web-ide.grid") THEN KILL "internal/temp/web-ide.grid": web_ide_file = SHELL("web-ide-grid")
    ' the last one was opened or, with Cancel at the question about unsaved text, not
    web_ide_device = 0
    IF _FILEEXISTS("internal/temp/web-ide.open") = 0 THEN EXIT FUNCTION
    web_ide_file = FREEFILE
    OPEN "internal/temp/web-ide.open" FOR INPUT AS #web_ide_file
    LINE INPUT #web_ide_file, IdeOpenFile
    CLOSE #web_ide_file
    KILL "internal/temp/web-ide.open"
    web_ide_device = -1
    web_ide_open& = -1
END FUNCTION

' After that question and before the IDE loads a file: the page puts it there now, as the answer may have been a save
' to the same name
SUB web_ide_place
    DIM web_ide_said AS LONG
    IF web_ide_device THEN web_ide_said = SHELL("web-ide-place " + IdeOpenFile)
END SUB

' Before the IDE looks for curl to fetch a page of its help (docs/adr/1770-*.md, tools/web-ide/help.mjs): whether it
' renews the pages that it has kept, and the address of its wiki
SUB web_ide_help
    DIM web_ide_said AS LONG
    web_ide_said = SHELL("web-ide-wiki " + _TRIM$(STR$(Help_Recaching)) + " " + wikiBaseAddress$)
END SUB

' At each line, those of included files too, while the IDE goes over the program, which it does before Run and after each
' change (docs/adr/1929-*.md): tells the page ten times a second where it is, and whether a program is to be made. -1 when
' the person has pressed Stop in the page. The IDE then takes it as an error at this line, and Run goes over the program
' again, but not for a key that came before Stop and was not read yet (web_ide_queued).
' Nothing here waits: TIMER gives the page a turn when it is due, in which it draws and hears, also in a tab that nobody
' sees, where a browser lets a page's own timers end once a second at most.
FUNCTION web_ide_pass&
    DIM web_ide_name AS STRING, web_ide_line AS LONG
    STATIC web_ide_last AS DOUBLE
    IF ABS(TIMER(.001) - web_ide_last) < .1 THEN EXIT FUNCTION
    web_ide_passing = -1
    web_ide_name = ideprogname$: web_ide_line = idecompiledline
    IF inclevel THEN web_ide_name = incname$(inclevel): web_ide_line = inclinenumber(inclevel)
    web_ide_line = SHELL("web-ide-pass" + STR$(ABS(ideautorun <> 0)) + STR$(2 + (prepass <> 0)) + STR$(web_ide_line) + CHR$(10) + web_ide_name)
    web_ide_last = TIMER(.001)
    IF web_ide_line <> 1 THEN EXIT FUNCTION
    web_ide_stopped = -1: web_ide_queued = -1
    web_ide_pass& = -1
END FUNCTION

' In place of statements that qbooster does not have yet (standins.mjs)
SUB web_ide_nothing
END SUB
