' SELECT CASE: numbers, strings, lists, ranges, IS, ELSE, no match, nesting, evaluation of the selector once, float selector compares
$CONSOLE:ONLY
DIM i AS INTEGER, s AS STRING, f AS SINGLE
FOR i = 0 TO 12
    SELECT CASE i
        CASE 1, 3, 5: PRINT i; "odd small"
        CASE 2 TO 4: PRINT i; "two to four"
        CASE IS >= 10, 6: PRINT i; "ten up or six"
        CASE IS < 1: PRINT i; "below one"
        CASE ELSE: PRINT i; "else"
    END SELECT
NEXT
FOR i = 1 TO 6
    SELECT CASE MID$("apple banana cherry kiwi Zed ", i * 5 - 4, 5)
        CASE "apple"
            PRINT "fruit a"
        CASE "banan", "cherr"
            PRINT "fruit b or c"
        CASE "a" TO "m"
            PRINT "a to m"
        CASE IS < "a"
            PRINT "below a"
        CASE ELSE
            PRINT "other"
    END SELECT
NEXT
SELECT CASE 7
    CASE 1
        PRINT "no"
END SELECT
PRINT "after no match"
SELECT CASE Side%(3)
    CASE 1: PRINT "one"
    CASE 2: PRINT "two"
    CASE 3: PRINT "three"
END SELECT
f = 2.1
SELECT CASE f
    CASE 2.1: PRINT "f is 2.1"
    CASE ELSE: PRINT "f is not 2.1"
END SELECT
IF f = 2.1 THEN PRINT "IF f = 2.1 true"
SELECT CASE f * 2
    CASE 4.2: PRINT "f*2 is 4.2"
    CASE ELSE: PRINT "f*2 is not 4.2"
END SELECT
SELECT CASE 2.5
    CASE 2 TO 3: PRINT "2.5 in 2 TO 3"
END SELECT
s = "b"
SELECT CASE s
    CASE "a"
        PRINT "a"
    CASE "b"
        SELECT CASE i
            CASE 7: PRINT "nested seven"
            CASE ELSE: PRINT "nested"; i
        END SELECT
END SELECT
SELECT CASE i
CASE 7
    PRINT "first match wins"
CASE 7
    PRINT "second"
END SELECT
SYSTEM

FUNCTION Side% (n AS INTEGER)
    PRINT "Side called"
    Side% = n
END FUNCTION
