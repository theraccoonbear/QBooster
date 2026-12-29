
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

' After a compile that left no program: -1 when the page says that it is not for the program, as it was stopped or
' could not get its files. The IDE is then as before it, and Run builds again without a change of the text; after a
' compile that failed it does so only when the text has changed.
FUNCTION web_ide_again&
    IF idemode = 0 OR _FILEEXISTS(tmpdir$ + "web-ide.again") = 0 THEN EXIT FUNCTION
    KILL tmpdir$ + "web-ide.again"
    web_ide_again& = -1
END FUNCTION

' In place of statements that qbooster does not have yet (source.json, standins)
SUB web_ide_nothing
END SUB
