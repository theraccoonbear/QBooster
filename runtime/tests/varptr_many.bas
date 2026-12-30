' Many VARPTR$ names (docs/adr/1597-*.md): the entries of variables that are gone are used again, a full table is error 7, freeing strings does not search it, and a name just gone is the last to be used again; run by scripts/headless-output-test.sh
$CONSOLE:ONLY
DIM k AS STRING, i AS LONG, r AS LONG, e AS LONG, n AS LONG
ON ERROR GOTO handler
PLAY "MB T255 L64"
FOR r = 1 TO 4
    REDIM a(40000) AS STRING
    FOR i = 1 TO 40000
        k = VARPTR$(a(i))
    NEXT i
    a(40000) = "O3"
    PLAY "X" + k
    IF e THEN PRINT "round"; r; "error"; e: e = 0
NEXT r
PRINT "names of variables that are gone are used again"
REDIM a(70000) AS STRING
FOR i = 1 TO 70000
    k = VARPTR$(a(i))
    IF e THEN EXIT FOR
    n = i
NEXT i
PRINT "names at once:"; n; "then error"; e
Calls "full table"
REDIM a(1) AS STRING
Calls "table of names that are gone"
k = VARPTR$(a(1))
REDIM a(1) AS STRING
REDIM b(100) AS STRING
e = 0
FOR i = 1 TO 100
    b(i) = VARPTR$(b(i))
    b(i) = "O3"
NEXT i
PRINT "100 new names:"; e
PLAY "X" + k
PRINT "the name just gone:"; e
SYSTEM
handler:
e = ERR
RESUME NEXT
SUB Calls (t AS STRING)
    DIM t0 AS DOUBLE, i AS LONG
    t0 = TIMER(.001)
    FOR i = 1 TO 400000
        TwoStrings
    NEXT i
    t0 = TIMER(.001) - t0
    IF t0 < 0 THEN t0 = t0 + 86400
    IF t0 < 5 THEN PRINT t; ": calls are quick" ELSE PRINT t; ": 400000 calls took"; t0; "s"
END SUB
SUB TwoStrings
    DIM a AS STRING, b AS STRING
    a = "x"
    b = "y"
END SUB
