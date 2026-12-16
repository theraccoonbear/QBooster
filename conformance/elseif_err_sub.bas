' IF/ELSEIF conditions that raise a handled error inside a SUB and a FUNCTION under ON ERROR ... RESUME NEXT, with element 0 making the failing condition true and false
$CONSOLE:ONLY
DIM SHARED a(1 TO 4) AS INTEGER
DIM r AS LONG
ON ERROR GOTO handler
a(1) = 10
Deferred 7
Deferred 2
a(1) = -1
Deferred 7
r = Picked(7)
PRINT "Picked:"; r
a(1) = 10
r = Picked(7)
PRINT "Picked:"; r
r = Picked(3)
PRINT "Picked:"; r
FirstCond 7
a(1) = 10
FirstCond 7
PRINT "done"
SYSTEM

handler:
PRINT "error"; ERR; "at line"; _ERRORLINE
RESUME NEXT

SUB Deferred (i AS INTEGER)
    DIM k AS INTEGER, x AS LONG
    k = i
    x = a(1) + 1
    IF x = -5 THEN
        PRINT "no"
    ELSEIF a(k) > 0 THEN
        PRINT "pos"
    END IF
    x = a(1) + 2
    PRINT x
    IF x = -5 THEN
        PRINT "no"
    ELSEIF a(k) > 0 THEN
        PRINT "pos 2"
    ELSE
        PRINT "else 2"
    END IF
    PRINT "end Deferred"
END SUB

FUNCTION Picked& (i AS INTEGER)
    DIM t AS LONG
    t = 0
    IF i = 0 THEN
        t = 1
    ELSEIF a(i) = 10 THEN
        t = 2
    ELSEIF a(i) = -1 THEN
        t = 3
    ELSE
        t = 4
    END IF
    Picked& = t * 10 + i
END FUNCTION

SUB FirstCond (i AS INTEGER)
    IF a(i) > 0 THEN
        PRINT "FirstCond then"
    ELSEIF a(i) < 0 THEN
        PRINT "FirstCond elseif"
    ELSE
        PRINT "FirstCond else"
    END IF
    IF a(i) > 0 THEN PRINT "single then" ELSE PRINT "single else"
    PRINT "end FirstCond"
END SUB
