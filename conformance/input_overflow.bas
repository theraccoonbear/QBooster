' INPUT # numbers that do not fit the target: error 6, the target gets 0, later targets of the statement are not read
$CONSOLE:ONLY
DIM SHARED c AS STRING
c = CHR$(13) + CHR$(10)
ON ERROR GOTO bad

SUB Make (nm AS STRING, text AS STRING)
    DIM h AS INTEGER
    h = FREEFILE
    OPEN nm FOR BINARY AS #h
    PUT #h, , text
    CLOSE #h
END SUB
DIM i AS INTEGER, l AS LONG, q AS _INTEGER64, s AS SINGLE, d AS DOUBLE, x AS _FLOAT, t AS STRING, n AS INTEGER

Make "ov.tmp", "40000,99,3000000000,98,1e39,97,1e309,96,9223372036854775808,95,-9223372036854775809,94,1e19,93,&HFFFF,92,&H8000,91,&HFFFFFFFF,90,&H7FFFFFFF,89" + c

OPEN "ov.tmp" FOR INPUT AS #1
i = 5: l = 5: q = 5: s = 5: d = 5: x = 5
INPUT #1, i
PRINT "i="; i
INPUT #1, i
PRINT "i="; i
INPUT #1, l
PRINT "l="; l
INPUT #1, i
PRINT "i="; i
INPUT #1, s
PRINT "s="; s
INPUT #1, i
PRINT "i="; i
INPUT #1, d
PRINT "d="; d
INPUT #1, i
PRINT "i="; i
INPUT #1, q
PRINT "q="; q
INPUT #1, i
PRINT "i="; i
INPUT #1, q
PRINT "q="; q
INPUT #1, i
PRINT "i="; i
INPUT #1, l
PRINT "l="; l
INPUT #1, i
PRINT "i="; i
INPUT #1, i
PRINT "i="; i
INPUT #1, i
PRINT "i="; i
INPUT #1, i
PRINT "i="; i
INPUT #1, i
PRINT "i="; i
INPUT #1, l
PRINT "l="; l
INPUT #1, i
PRINT "i="; i
INPUT #1, l
PRINT "l="; l
INPUT #1, i
PRINT "i="; i
CLOSE #1

PRINT "several targets"
OPEN "ov.tmp" FOR INPUT AS #1
i = 7: l = 7: q = 7: t = "keep"
INPUT #1, i, l, q
PRINT i; l; q
INPUT #1, l, i, t
PRINT l; i; "["; t; "]"
CLOSE #1

Make "ov2.tmp", "1" + STRING$(300, "7") + ",2,3" + c + "4," + STRING$(300, "0") + "5,6" + c + "1e" + STRING$(25, "9") + ",8" + c + "9"
OPEN "ov2.tmp" FOR INPUT AS #1
d = 5
FOR n = 1 TO 10
    IF EOF(1) THEN EXIT FOR
    INPUT #1, d
    PRINT n; d
NEXT
CLOSE #1
KILL "ov.tmp": KILL "ov2.tmp"
SYSTEM
bad:
PRINT "  error"; ERR
RESUME NEXT
