' browser: files saved in the directory the page starts in, _STARTDIR$, are there after a reload, saved under its path or with no path at all, and the program's own directory stays the current one, with the files packaged there (docs/adr/1067-*.md). The argument is the directory expected; one run per page load, printed as files_persist's sections are
$CONSOLE:ONLY
DIM l$, own$
PRINT "started in the expected directory"; (_STARTDIR$ = COMMAND$(1) + "/")
own$ = LEFT$(COMMAND$(0), _INSTRREV(COMMAND$(0), "/"))
PRINT "the program's directory is current"; (_CWD$ = own$)
OPEN "data/note.txt" FOR INPUT AS #1
LINE INPUT #1, l$
CLOSE #1
PRINT "packaged: "; l$
OneMore _STARTDIR$ + "saved.txt"
CHDIR _STARTDIR$
OneMore "bare.txt"
CHDIR own$
PRINT "still packaged"; _FILEEXISTS("data/note.txt")
SYSTEM

' prints what the runs before left in the file and adds a line
SUB OneMore (f$)
    DIM l$, n AS LONG
    IF _FILEEXISTS(f$) THEN
        OPEN f$ FOR INPUT AS #1
        DO UNTIL EOF(1)
            LINE INPUT #1, l$
            n = n + 1
            PRINT "kept: "; l$
        LOOP
        CLOSE #1
    ELSE
        PRINT "no file yet"
    END IF
    OPEN f$ FOR APPEND AS #1
    PRINT #1, "line"; n + 1
    CLOSE #1
END SUB
