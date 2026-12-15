' OPEN for OUTPUT/APPEND/INPUT/BINARY, PRINT #, LINE INPUT # (LF, CRLF, no final newline), EOF, LOF, PUT #, FREEFILE, CLOSE forms, KILL, MKDIR, _FILEEXISTS, _DIREXISTS, _READFILE$, _FILES$
$CONSOLE:ONLY
DIM f AS INTEGER, g AS LONG, s AS STRING, n AS INTEGER
PRINT "freefile"; FREEFILE
f = FREEFILE
OPEN "out.txt" FOR OUTPUT AS #f
PRINT "freefile while open"; FREEFILE
PRINT #f, "line one"
PRINT #f, 42; -3.5; "x"
PRINT #f, "a"; "b",
PRINT #f, "c", "d"
PRINT #f,
PRINT #f, 1, 2
CLOSE #f
OPEN "out.txt" FOR APPEND AS #2
PRINT #2, "appended"
CLOSE 2
PRINT "_READFILE$:"
PRINT _READFILE$("out.txt");
OPEN "out.txt" FOR INPUT AS #1
PRINT "LOF"; LOF(1)
n = 0
DO WHILE NOT EOF(1)
    LINE INPUT #1, s
    n = n + 1
    PRINT n; "["; s; "]"
LOOP
CLOSE
OPEN "crlf.bin" FOR BINARY AS #3
s = "one" + CHR$(13) + CHR$(10) + "two" + CHR$(13) + CHR$(10) + CHR$(13) + CHR$(10) + "last"
PUT #3, , s
PRINT "LOF binary"; LOF(3)
s = "O": PUT #3, 1, s
CLOSE #3
OPEN "crlf.bin" FOR INPUT AS #4
DO UNTIL EOF(4)
    LINE INPUT #4, s
    PRINT "["; s; "]"; LEN(s)
LOOP
CLOSE #4
OPEN "empty.txt" FOR OUTPUT AS #1: CLOSE #1
OPEN "empty.txt" FOR INPUT AS #1
PRINT "empty: EOF"; EOF(1); "LOF"; LOF(1)
CLOSE #1
OPEN "a.txt" FOR OUTPUT AS #1
OPEN "b.txt" FOR OUTPUT AS #2
PRINT "two open, freefile"; FREEFILE
CLOSE #1, #2
PRINT _FILEEXISTS("out.txt"); _FILEEXISTS("nope.txt"); _DIREXISTS("."); _DIREXISTS("out.txt"); _DIREXISTS("nodir")
MKDIR "sub"
PRINT _DIREXISTS("sub"); _FILEEXISTS("sub")
OPEN "sub/only.dat" FOR OUTPUT AS #1: CLOSE #1
PRINT "["; _FILES$("sub/*.dat"); "]["; _FILES$; "]"
PRINT "["; _FILES$("sub/*.none"); "]"
KILL "sub/only.dat"
PRINT _FILEEXISTS("sub/only.dat")
KILL "a.txt"
KILL "b.txt"
PRINT _FILEEXISTS("a.txt"); _FILEEXISTS("b.txt")
PRINT "end"
SYSTEM
