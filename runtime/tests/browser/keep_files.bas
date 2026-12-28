' browser: files a page keeps (scripts/web-build.sh, docs/adr/1067-*.md), one part per argument, each run three times over the files the runs before left: "bare", a file saved with no path, beside the program; "name", NAME from the program's folder into the start folder and back; "empty", a file emptied with OPEN FOR OUTPUT and CLOSE, and nothing else changed; "mounts", with the kept folder "saves" in the program's folder, which moves neither into it nor away from it (the second is the page's own: with qb64pe there are no mounts, and the folder moves)
$CONSOLE:ONLY
DIM SHARED e AS INTEGER
DIM s$, n AS LONG
s$ = _STARTDIR$
IF RIGHT$(s$, 1) <> "/" THEN s$ = s$ + "/"
ON ERROR GOTO bad
SELECT CASE COMMAND$(1)
    CASE "bare"
        ShowFile "bare.txt"
        OPEN "bare.txt" FOR APPEND AS #1
        PRINT #1, "a line"
        CLOSE #1
    CASE "name"
        ShowFile s$ + "final.dat"
        IF _FILEEXISTS(s$ + "final.dat") THEN n = 1
        MakeFile "tmp.dat", "text" + STR$(n)
        e = 0: NAME "tmp.dat" AS s$ + "final.dat"
        PRINT "a file: error"; e; _FILEEXISTS("tmp.dat")
        ShowFile s$ + "final.dat"
        ' a folder with a folder in it; from the second run on the new name is a folder with files
        IF NOT _DIREXISTS("d") THEN MKDIR "d": MKDIR "d/sub": MakeFile "d/one.txt", "one": MakeFile "d/sub/two.txt", "two"
        e = 0: NAME "d" AS s$ + "moved"
        PRINT "a folder: error"; e; _DIREXISTS("d")
        ShowFile s$ + "moved/one.txt"
        ShowFile s$ + "moved/sub/two.txt"
        MKDIR "d2"
        IF NOT _DIREXISTS(s$ + "hollow") THEN MKDIR s$ + "hollow"
        e = 0: NAME "d2" AS s$ + "hollow": PRINT "a folder onto an empty folder: error"; e; _DIREXISTS("d2"); _DIREXISTS(s$ + "hollow")
        MKDIR "d2"
        e = 0: NAME "d2" AS s$ + "final.dat": PRINT "a folder onto a file: error"; e; _DIREXISTS("d2"); _FILEEXISTS(s$ + "final.dat")
        RMDIR "d2"
        MakeFile "f", "f"
        e = 0: NAME "f" AS s$ + "hollow": PRINT "a file onto a folder: error"; e; _FILEEXISTS("f"); _DIREXISTS(s$ + "hollow")
        e = 0: NAME "f" AS s$ + "missing/f": PRINT "a file into a missing folder: error"; e; _FILEEXISTS("f")
        e = 0: NAME "none" AS s$ + "x": PRINT "a missing file: error"; e; _FILEEXISTS(s$ + "x")
        MakeFile s$ + "back.txt", "back"
        e = 0: NAME s$ + "back.txt" AS "back.txt": PRINT "from the start folder: error"; e; _FILEEXISTS(s$ + "back.txt")
        ShowFile "back.txt"
        ' a file that is open: what is written to it later is under the new name
        ShowFile s$ + "open.txt"
        OPEN "open.txt" FOR OUTPUT AS #1
        PRINT #1, "before"; n
        e = 0: NAME "open.txt" AS s$ + "open.txt"
        PRINT #1, "after"; n
        CLOSE #1
        PRINT "an open file: error"; e; _FILEEXISTS("open.txt")
        ShowFile s$ + "open.txt"
    CASE "mounts"
        IF NOT _DIREXISTS("saves") THEN MKDIR "saves"
        e = 0: NAME _CWD$ AS "saves/x": PRINT "a folder into itself: error"; e; _DIREXISTS("saves/x")
        IF COMMAND$(2) <> "" THEN e = 0: NAME _CWD$ AS COMMAND$(2): PRINT "a folder that holds a kept one: error"; e; _DIREXISTS(COMMAND$(2)); _DIREXISTS("saves")
    CASE "empty"
        IF _FILEEXISTS(s$ + "t.txt") THEN
            OPEN s$ + "t.txt" FOR BINARY AS #1
            PRINT "length"; LOF(1)
            CLOSE #1
            OPEN s$ + "t.txt" FOR OUTPUT AS #1
            CLOSE #1
        ELSE
            PRINT "no file yet"
            MakeFile s$ + "t.txt", "one line"
        END IF
END SELECT
SYSTEM
bad:
e = ERR
RESUME NEXT

SUB ShowFile (f$)
    DIM l$
    IF NOT _FILEEXISTS(f$) THEN PRINT "no file yet": EXIT SUB
    OPEN f$ FOR INPUT AS #2
    DO UNTIL EOF(2)
        LINE INPUT #2, l$
        PRINT "kept: "; l$
    LOOP
    CLOSE #2
END SUB

SUB MakeFile (f$, text$)
    OPEN f$ FOR OUTPUT AS #3
    PRINT #3, text$
    CLOSE #3
END SUB
