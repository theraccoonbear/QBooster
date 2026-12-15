' INPUT # into strings: quotes, commas, trimmed spaces and tabs, empty fields, line ends, trailing text after a quote
$CONSOLE:ONLY
DIM SHARED c AS STRING
c = ""
ON ERROR GOTO bad

SUB Make (nm AS STRING, text AS STRING)
    DIM h AS INTEGER
    h = FREEFILE
    OPEN nm FOR BINARY AS #h
    PUT #h, , text
    CLOSE #h
END SUB

SUB Dump (nm AS STRING, nvars AS INTEGER)
    DIM h AS INTEGER, a AS STRING, b AS STRING, d AS STRING, n AS INTEGER
    h = FREEFILE
    OPEN nm FOR INPUT AS #h
    PRINT "-- "; nm; ":"
    DO WHILE NOT EOF(h)
        n = n + 1
        a = "?": b = "?": d = "?"
        IF nvars = 1 THEN INPUT #h, a
        IF nvars = 2 THEN INPUT #h, a, b
        IF nvars = 3 THEN INPUT #h, a, b, d
        PRINT n; "["; a; "]["; b; "]["; d; "] eof="; EOF(h)
        IF n > 20 THEN EXIT DO
    LOOP
    CLOSE #h
    KILL nm
END SUB

DIM q AS STRING
q = CHR$(34)
c = CHR$(13) + CHR$(10)
Make "is1.tmp", q + "a" + q + "," + q + "b" + q + "," + q + "c" + q + c + q + "d" + q + "," + q + "e" + q + "," + q + "f" + q + c
Dump "is1.tmp", 3
Make "is2.tmp", "x, y ,z" + c + "  lead,trail  ,  both  " + c + CHR$(9) + "tab" + CHR$(9) + "," + CHR$(9) + "t2" + CHR$(9) + ",t3" + c
Dump "is2.tmp", 3
Make "is3.tmp", q + "a,b" + q + ",c" + c + q + " sp " + q + "," + q + q + "," + q + "x,y,z" + q + c
Dump "is3.tmp", 3
Make "is4.tmp", ",," + c + ",x," + c + "a,," + c
Dump "is4.tmp", 3
Make "is5.tmp", q + "abc" + q + "def,ghi" + c + q + "q1" + q + "   ,   " + q + "q2" + q + c + "after" + c
Dump "is5.tmp", 2
Make "is6.tmp", "a" + CHR$(10) + "b" + CHR$(10) + "c" + CHR$(13) + "d" + CHR$(13) + "e" + CHR$(10) + CHR$(13) + "f" + CHR$(13) + CHR$(10) + "g"
Dump "is6.tmp", 1
Make "is7.tmp", "a" + c + c + "b" + c + c + c + "c" + c
Dump "is7.tmp", 1
Make "is8.tmp", q + "open quote runs to the end" + c + "next, line"
Dump "is8.tmp", 1
Make "is9.tmp", "one," + c + "two" + c + "three" + c + "four,five" + c + "six"
Dump "is9.tmp", 2
Make "is10.tmp", "12,1e3,&HFF,-.5" + c + "  7  ,  8  " + c
Dump "is10.tmp", 2
Make "is11.tmp", "no newline at all"
Dump "is11.tmp", 1
Make "is12.tmp", "last item,x" + c + "tail"
Dump "is12.tmp", 1
SYSTEM
bad:
PRINT "  error"; ERR
RESUME NEXT
