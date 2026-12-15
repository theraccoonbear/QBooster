' INPUT # at the end of the file: error 62, targets before the failing one keep their reads, EOF() after the last item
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

DIM a AS STRING, b AS STRING, d AS DOUBLE, e AS DOUBLE, l AS LONG

PRINT "empty file"
Make "eo1.tmp", ""
OPEN "eo1.tmp" FOR INPUT AS #1
PRINT "eof="; EOF(1)
d = 5: a = "keep"
INPUT #1, d
PRINT d
INPUT #1, a
PRINT "["; a; "]"
CLOSE #1

PRINT "two items, three targets"
Make "eo2.tmp", "1,two" + c
OPEN "eo2.tmp" FOR INPUT AS #1
d = 5: a = "keep": b = "keep": e = 5
INPUT #1, d, a, b
PRINT d; "["; a; "]["; b; "]"
PRINT "eof="; EOF(1)
INPUT #1, e
PRINT e
CLOSE #1

PRINT "number then number past the end"
Make "eo3.tmp", "10" + c + "20"
OPEN "eo3.tmp" FOR INPUT AS #1
d = 1: e = 2: l = 3
INPUT #1, d, e, l
PRINT d; e; l; "eof="; EOF(1)
CLOSE #1

PRINT "blank lines at the end"
Make "eo4.tmp", "1" + c + c + c
OPEN "eo4.tmp" FOR INPUT AS #1
PRINT "eof="; EOF(1)
INPUT #1, d
PRINT d; "eof="; EOF(1)
INPUT #1, d
PRINT d; "eof="; EOF(1)
INPUT #1, d
PRINT d; "eof="; EOF(1)
INPUT #1, d
PRINT d; "eof="; EOF(1)
CLOSE #1

PRINT "CHR$(26) ends the file"
Make "eo5.tmp", "5,6" + CHR$(26) + "7,8" + c
OPEN "eo5.tmp" FOR INPUT AS #1
INPUT #1, d, e
PRINT d; e; "eof="; EOF(1)
INPUT #1, d
PRINT d
CLOSE #1

PRINT "string at the end"
Make "eo6.tmp", "x,y"
OPEN "eo6.tmp" FOR INPUT AS #1
INPUT #1, a
PRINT "["; a; "]"; EOF(1)
INPUT #1, b
PRINT "["; b; "]"; EOF(1)
INPUT #1, a
PRINT "["; a; "]"; EOF(1)
CLOSE #1

PRINT "only spaces left"
Make "eo7.tmp", "9," + c + "   "
OPEN "eo7.tmp" FOR INPUT AS #1
INPUT #1, d, e
PRINT d; e; EOF(1)
INPUT #1, d
PRINT d
CLOSE #1

PRINT "LINE INPUT after INPUT"
Make "eo8.tmp", "1,2,rest of line" + c + "next line" + c
OPEN "eo8.tmp" FOR INPUT AS #1
INPUT #1, d, e
LINE INPUT #1, a
PRINT d; e; "["; a; "]"
LINE INPUT #1, a
PRINT "["; a; "]"; EOF(1)
CLOSE #1
KILL "eo1.tmp": KILL "eo2.tmp": KILL "eo3.tmp": KILL "eo4.tmp": KILL "eo5.tmp": KILL "eo6.tmp": KILL "eo7.tmp": KILL "eo8.tmp"
SYSTEM
bad:
PRINT "  error"; ERR
RESUME NEXT
