' browser: files moved with NAME, with nothing, a refused store, a failed directory or a closed page in between (scripts/web-test-keep.mjs, docs/adr/1067-*.md): "make" saves files in the program's folder and the start folder, "move" moves some from one to the other and some inside the start folder, and then goes on saving; "look" shows every file
$CONSOLE:ONLY
DIM SHARED e AS INTEGER, s$
s$ = _STARTDIR$
IF RIGHT$(s$, 1) <> "/" THEN s$ = s$ + "/"
ON ERROR GOTO bad
SELECT CASE COMMAND$(1)
    CASE "make"
        MakeFile "big.dat", STRING$(2000000, "b")
        MakeFile "log.txt", "old log"
        MakeFile "over.txt", "new over"
        MakeFile "stay.txt", "old stay"
        MKDIR "dir"
        MakeFile "dir/x.txt", "in dir"
        MKDIR "hollow"
        MakeFile s$ + "over.txt", "old over"
        MakeFile s$ + "in1.txt", "new in"
        MakeFile s$ + "in2.txt", "old in"
        MKDIR "solo"
        MakeFile "solo/y.txt", "alone"
        MakeFile "was.txt", "was file"
        MakeFile "chain.txt", "chained"
        MakeFile "gone.txt", "gone"
        MakeFile "back.txt", "back"
        MakeFile "swap.txt", "swap 1"
        MakeFile s$ + "swap.txt", "swap 2"
        PRINT "made"
    CASE "move"
        Move "big.dat", s$ + "big.dat"
        Move "dir", s$ + "dir"
        Move "hollow", s$ + "hollow"
        ' a new folder with the old name
        MKDIR "dir"
        MakeFile "dir/new.txt", "new"
        Move "over.txt", s$ + "over.txt"
        Move s$ + "in1.txt", s$ + "in2.txt"
        ' the old name is used again at once
        Move "log.txt", s$ + "log.old"
        MakeFile "log.txt", "new log"
        ' the same with a file that was made just before and is stored nowhere
        MakeFile "fresh.txt", "fresh 1"
        Move "fresh.txt", s$ + "fresh.txt"
        MakeFile "fresh.txt", "fresh 2"
        ' the folder the file was in goes, and a file's name becomes a folder's
        Move "solo/y.txt", s$ + "y.txt"
        RMDIR "solo"
        Move "was.txt", s$ + "was.txt"
        MKDIR "was.txt"
        MakeFile "was.txt/in.txt", "below"
        ' there and back again, under other names and under the old one
        Move "chain.txt", s$ + "c1"
        Move s$ + "c1", "c2"
        Move "c2", s$ + "c3"
        Move "back.txt", s$ + "back.txt"
        Move s$ + "back.txt", "back.txt"
        ' deleted under the new name
        Move "gone.txt", s$ + "gone.txt"
        KILL s$ + "gone.txt"
        ' two files change places
        Move "swap.txt", s$ + "t"
        Move s$ + "swap.txt", "swap.txt"
        Move s$ + "t", s$ + "swap.txt"
        ' other changes in the folder that files were moved from, at once and later
        MakeFile "stay.txt", "new stay"
        _DELAY .3
        MakeFile "later.txt", "later"
    CASE "look"
        ShowFile "big.dat"
        ShowFile "log.txt"
        ShowFile "over.txt"
        ShowFile "stay.txt"
        ShowFile "later.txt"
        ShowFile "dir/x.txt"
        ShowFile "dir/new.txt"
        ShowFile "fresh.txt"
        ShowFile "was.txt"
        ShowFile "was.txt/in.txt"
        ShowFile "solo/y.txt"
        ShowFile "chain.txt"
        ShowFile "c2"
        ShowFile "back.txt"
        ShowFile "gone.txt"
        ShowFile "swap.txt"
        PRINT "folders"; _DIREXISTS("solo"); _DIREXISTS("hollow"); _DIREXISTS(s$ + "hollow")
        PRINT "the start folder"
        ShowFile s$ + "big.dat"
        ShowFile s$ + "log.old"
        ShowFile s$ + "over.txt"
        ShowFile s$ + "in1.txt"
        ShowFile s$ + "in2.txt"
        ShowFile s$ + "dir/x.txt"
        ShowFile s$ + "fresh.txt"
        ShowFile s$ + "y.txt"
        ShowFile s$ + "was.txt"
        ShowFile s$ + "c3"
        ShowFile s$ + "back.txt"
        ShowFile s$ + "gone.txt"
        ShowFile s$ + "swap.txt"
END SELECT
SYSTEM
bad:
e = ERR
RESUME NEXT

SUB Move (from$, to$)
    e = 0: NAME from$ AS to$
    PRINT "error"; e
END SUB

SUB ShowFile (f$)
    DIM l$
    IF NOT _FILEEXISTS(f$) THEN PRINT "no file": EXIT SUB
    OPEN f$ FOR BINARY AS #2
    l$ = SPACE$(LOF(2))
    GET #2, , l$
    PRINT LEN(l$); LEFT$(l$, 8)
    CLOSE #2
END SUB

SUB MakeFile (f$, text$)
    OPEN f$ FOR OUTPUT AS #3
    PRINT #3, text$;
    CLOSE #3
END SUB
