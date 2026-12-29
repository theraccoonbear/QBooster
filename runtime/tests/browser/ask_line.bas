' browser: lines of console input typed into the page: before the program asks, after it, pasted, composed; and END's Enter (docs/adr/1830-*.md); music plays meanwhile (docs/adr/1339-*.md)
$CONSOLE:ONLY
DIM a AS STRING, b AS STRING, n AS LONG, i AS LONG
PRINT "begin"
DO UNTIL _FILEEXISTS("/tmp/go"): _LIMIT 100: LOOP
PLAY "MBT60L1CDEF"
LINE INPUT "first: ", a
LINE INPUT "second: ", b
PRINT "["; a; "]["; b; "]"
INPUT "third"; a, n
PRINT "["; a; "]"; n
FOR i = 1 TO 3
    LINE INPUT a
    PRINT "["; a; "]"
NEXT
FOR i = 1 TO 200: PRINT "row"; i: NEXT
LINE INPUT "below: ", a
PRINT "["; a; "]"
END
