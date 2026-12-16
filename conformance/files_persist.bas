' Files one run leaves for the next: a counter and a log in a directory it makes, every byte value, a file and a directory made and removed on alternate runs. Three runs in one program; with the argument "once", one (the browser page's storage test, docs/adr/1067-*.md, loads it once per run).
$CONSOLE:ONLY
DIM runs AS INTEGER, r AS INTEGER
IF COMMAND$ = "once" THEN runs = 1 ELSE runs = 3
FOR r = 1 TO runs
    IF runs > 1 THEN PRINT "--- run"; r
    RunOnce
NEXT
SYSTEM

SUB RunOnce
    DIM n AS LONG, l$, b$, i AS INTEGER, ok AS INTEGER
    IF _FILEEXISTS("store/count.txt") THEN
        OPEN "store/count.txt" FOR INPUT AS #1
        INPUT #1, n
        CLOSE #1
        PRINT "count"; n
    ELSE
        PRINT "no count"
        IF NOT _DIREXISTS("store") THEN MKDIR "store"
    END IF
    OPEN "store/count.txt" FOR OUTPUT AS #1
    PRINT #1, n + 1
    CLOSE #1

    OPEN "store/log.txt" FOR APPEND AS #1
    PRINT #1, "run"; n + 1
    CLOSE #1
    OPEN "store/log.txt" FOR INPUT AS #1
    DO UNTIL EOF(1)
        LINE INPUT #1, l$
        PRINT "log: "; l$
    LOOP
    CLOSE #1

    IF _FILEEXISTS("store/bytes.bin") THEN
        OPEN "store/bytes.bin" FOR BINARY AS #1
        PRINT "bytes"; LOF(1);
        b$ = SPACE$(LOF(1))
        GET #1, 1, b$
        CLOSE #1
        ok = -1
        FOR i = 0 TO 255
            IF ASC(b$, i + 1) <> ((i + n) AND 255) THEN ok = 0
        NEXT
        PRINT ok
    END IF
    b$ = ""
    FOR i = 0 TO 255
        b$ = b$ + CHR$((i + n + 1) AND 255)
    NEXT
    OPEN "store/bytes.bin" FOR BINARY AS #1
    PUT #1, 1, b$
    CLOSE #1

    PRINT "gone.txt"; _FILEEXISTS("store/gone.txt"); "tmpdir"; _DIREXISTS("store/tmpdir")
    IF n MOD 2 = 0 THEN
        OPEN "store/gone.txt" FOR OUTPUT AS #1
        PRINT #1, "made by run"; n + 1
        CLOSE #1
        MKDIR "store/tmpdir"
    ELSE
        OPEN "store/gone.txt" FOR INPUT AS #1
        LINE INPUT #1, l$
        CLOSE #1
        PRINT "gone.txt: "; l$
        KILL "store/gone.txt"
        RMDIR "store/tmpdir"
    END IF
END SUB
