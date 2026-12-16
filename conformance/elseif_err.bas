' IF/ELSEIF/ELSE conditions that raise a handled error (subscript out of range, read as element 0) under ON ERROR ... RESUME NEXT, at module level: which line handles it and which block runs
$CONSOLE:ONLY
DIM a(1 TO 4) AS INTEGER
DIM i AS INTEGER, n AS INTEGER
ON ERROR GOTO handler
a(1) = 10
i = 7

PRINT "-- first ELSEIF true"
IF i = 0 THEN
    PRINT "if"
ELSEIF a(i) > 0 THEN
    PRINT "elseif 1a"
    PRINT "elseif 1b"
ELSE
    PRINT "else"
END IF
PRINT "after 1"

PRINT "-- first ELSEIF false, ELSE"
IF i = 0 THEN
    PRINT "if"
ELSEIF a(i) > 100 THEN
    PRINT "elseif"
ELSE
    PRINT "else a"
    PRINT "else b"
END IF
PRINT "after 2"

PRINT "-- first ELSEIF false, no ELSE"
IF i = 0 THEN
    PRINT "if"
ELSEIF a(i) > 100 THEN
    PRINT "elseif"
END IF
PRINT "after 3a"
PRINT "after 3b"

PRINT "-- ELSEIF true with an empty block"
IF i = 0 THEN
    PRINT "if"
ELSEIF a(i) > 0 THEN
END IF
PRINT "after 4"

PRINT "-- ELSEIF false with an empty block"
IF i = 0 THEN
    PRINT "if"
ELSEIF a(i) > 100 THEN
END IF
PRINT "after 5a"
PRINT "after 5b"

PRINT "-- second ELSEIF raises, true"
IF i = 0 THEN
    PRINT "if"
ELSEIF i = 1 THEN
    PRINT "elseif 1"
ELSEIF a(i) = 10 THEN
    PRINT "elseif 2"
ELSE
    PRINT "else"
END IF
PRINT "after 6"

PRINT "-- second ELSEIF raises, false, third true"
IF i = 0 THEN
    PRINT "if"
ELSEIF i = 1 THEN
    PRINT "elseif 1"
ELSEIF a(i) = 11 THEN
    PRINT "elseif 2"
ELSEIF i = 7 THEN
    PRINT "elseif 3a"
    PRINT "elseif 3b"
ELSE
    PRINT "else"
END IF
PRINT "after 7"

PRINT "-- first ELSEIF raises, false, second raises again, true"
IF i = 0 THEN
    PRINT "if"
ELSEIF a(i) > 100 THEN
    PRINT "elseif 1"
ELSEIF a(i + 1) > 0 THEN
    PRINT "elseif 2"
END IF
PRINT "after 8"

PRINT "-- every ELSEIF raises and is false, ELSE"
IF i = 0 THEN
    PRINT "if"
ELSEIF a(i) > 100 THEN
    PRINT "elseif 1"
ELSEIF a(i) > 200 THEN
    PRINT "elseif 2"
ELSE
    PRINT "else a"
    PRINT "else b"
END IF
PRINT "after 9"

PRINT "-- first IF condition raises, true"
IF a(i) > 0 THEN
    PRINT "if a"
    PRINT "if b"
ELSEIF a(i) > 0 THEN
    PRINT "elseif"
ELSE
    PRINT "else"
END IF
PRINT "after 10"

PRINT "-- first IF condition raises, false"
IF a(i) > 100 THEN
    PRINT "if a"
    PRINT "if b"
ELSEIF i = 7 THEN
    PRINT "elseif"
ELSE
    PRINT "else"
END IF
PRINT "after 11"

PRINT "-- single-line IF, condition true and false"
IF a(i) > 0 THEN PRINT "single then" ELSE PRINT "single else"
IF a(i) > 100 THEN PRINT "single then" ELSE PRINT "single else"
IF a(i) > 100 THEN PRINT "single then"
PRINT "after 12"

PRINT "-- ELSEIF raising inside an ELSEIF block"
IF i = 0 THEN
    PRINT "outer if"
ELSEIF a(i) > 0 THEN
    PRINT "outer elseif"
    IF i = 1 THEN
        PRINT "inner if"
    ELSEIF a(i + 2) > 100 THEN
        PRINT "inner elseif"
    END IF
    PRINT "inner after"
END IF
PRINT "after 13"

PRINT "-- ELSEIF with a string condition"
IF i = 0 THEN
    PRINT "if"
ELSEIF STR$(a(i)) = " 10" THEN
    PRINT "elseif string"
END IF
PRINT "after 14"

PRINT "-- ELSEIF in a loop"
FOR n = 1 TO 3
    IF n = 2 THEN
        PRINT "n = 2"
    ELSEIF a(n + 5) > 0 THEN
        PRINT "elseif"; n
    END IF
NEXT
PRINT "after 15:"; n
PRINT "done"
SYSTEM

handler:
PRINT "error"; ERR; "at line"; _ERRORLINE
RESUME NEXT
