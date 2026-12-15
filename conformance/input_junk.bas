' INPUT # into numbers from text that is not a number: no error, the text is skipped to the next comma or line end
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

DIM h AS INTEGER, d AS DOUBLE, n AS INTEGER, s AS STRING, l AS LONG

Make "junk1.tmp", "abc,12abc,1.2.3,--5,1e,+,-,&,&H,&Z,1 2,5-3,3,.,e5,1e+,7" + c + "8"
OPEN "junk1.tmp" FOR INPUT AS #1
DO WHILE NOT EOF(1)
    d = -99
    INPUT #1, d
    n = n + 1
    PRINT n; d
LOOP
CLOSE #1

n = 0
OPEN "junk1.tmp" FOR INPUT AS #1
DO WHILE NOT EOF(1)
    l = -99
    INPUT #1, l
    n = n + 1
    PRINT n; l;
LOOP
PRINT
CLOSE #1

Make "junk2.tmp", "12 34,5 6" + c + "7  ,  8,  9  x  ,10" + c + "11 , " + c + ",12" + c
OPEN "junk2.tmp" FOR INPUT AS #1
n = 0
DO WHILE NOT EOF(1)
    d = -99
    INPUT #1, d
    n = n + 1
    PRINT n; d;
    IF n > 12 THEN EXIT DO
LOOP
PRINT
CLOSE #1

Make "junk3.tmp", "name,12,rest" + c + "x," + CHR$(34) + "7" + CHR$(34) + ",3" + c
OPEN "junk3.tmp" FOR INPUT AS #1
INPUT #1, d
PRINT d
INPUT #1, d
PRINT d
INPUT #1, s
PRINT "["; s; "]"
INPUT #1, s, d, l
PRINT "["; s; "]"; d; l
CLOSE #1
KILL "junk1.tmp": KILL "junk2.tmp": KILL "junk3.tmp"
SYSTEM
bad:
PRINT "  error"; ERR
RESUME NEXT
