' SELECT EVERYCASE: every matching CASE runs, in order; CASE ELSE runs when none did; each CASE form
$CONSOLE:ONLY
DIM i AS INTEGER
FOR i = 0 TO 6
    PRINT i; ":";
    SELECT EVERYCASE i
        CASE 1
            PRINT " one";
        CASE 1, 3, 5
            PRINT " odd";
        CASE 2 TO 4
            PRINT " 2-4";
        CASE IS > 3
            PRINT " >3";
        CASE IS < 1
            PRINT " <1";
        CASE IS = 2
            PRINT " =2";
        CASE IS <> 2, 6
            PRINT " <>2";
        CASE IS >= 5
            PRINT " >=5";
        CASE IS <= 0
            PRINT " <=0";
        CASE 4 TO 4, IS > 5
            PRINT " 4|>5";
    END SELECT
    PRINT
NEXT
' CASE ELSE: only when no CASE ran
FOR i = 1 TO 4
    SELECT EVERYCASE i
        CASE 1, 2
            PRINT "a";
        CASE 2, 3
            PRINT "b";
        CASE ELSE
            PRINT "else";
    END SELECT
    PRINT i
NEXT
' only CASE ELSE
SELECT EVERYCASE i
    CASE ELSE
        PRINT "alone"
END SELECT
' no CASE matches and no CASE ELSE
SELECT EVERYCASE 99
    CASE 1
        PRINT "no"
END SELECT
PRINT "after"
' strings
DIM s AS STRING
FOR i = 1 TO 3
    s = MID$("abc", i, 1)
    SELECT EVERYCASE s
        CASE "a", "b"
            PRINT "ab ";
        CASE "b" TO "c"
            PRINT "bc ";
        CASE IS > "a"
            PRINT ">a ";
        CASE ELSE
            PRINT "else ";
    END SELECT
    PRINT s
NEXT
' floats
DIM f AS SINGLE
f = 1.5
SELECT EVERYCASE f
    CASE 1 TO 2
        PRINT "1-2"
    CASE 1.5
        PRINT "1.5"
    CASE IS > 1.4
        PRINT ">1.4"
    CASE 2
        PRINT "2"
END SELECT
' a CASE body that changes the selector: a plain variable is read by every CASE, an expression once
i = 1
SELECT EVERYCASE i
    CASE 1
        PRINT "first"
        i = 2
    CASE 2
        PRINT "second"
    CASE 1
        PRINT "third"
END SELECT
i = 1
SELECT EVERYCASE i + 0
    CASE 1
        PRINT "expr first"
        i = 2
    CASE 2
        PRINT "expr second"
    CASE 1
        PRINT "expr third"
END SELECT
s = "x"
SELECT EVERYCASE s
    CASE "x"
        PRINT "str x"
        s = "y"
    CASE "y"
        PRINT "str y"
    CASE ELSE
        PRINT "str else"
END SELECT
f = 1
SELECT EVERYCASE f
    CASE 1
        PRINT "single 1"
        f = 2
    CASE 2
        PRINT "single 2"
END SELECT
DIM arr(2) AS LONG
arr(1) = 1
SELECT EVERYCASE arr(1)
    CASE 1
        PRINT "elem 1"
        arr(1) = 2
    CASE 2
        PRINT "elem 2"
END SELECT
' nested, and a plain SELECT CASE inside an EVERYCASE
i = 3
SELECT EVERYCASE i
    CASE 3
        SELECT EVERYCASE i + 1
            CASE 4
                PRINT "inner 4"
            CASE IS > 0
                PRINT "inner >0"
        END SELECT
    CASE IS > 2
        SELECT CASE i
            CASE 3
                PRINT "plain 3"
            CASE IS > 2
                PRINT "plain >2"
        END SELECT
    CASE ELSE
        PRINT "else"
END SELECT
' on one line each
i = 5: SELECT EVERYCASE i: CASE 5: PRINT "five": CASE IS > 4: PRINT "big": END SELECT
CALL Sub1(2)
CALL Sub1(7)
SYSTEM

SUB Sub1 (n AS INTEGER)
    SELECT EVERYCASE n
        CASE 1 TO 5
            PRINT "small";
        CASE 2
            PRINT " two";
        CASE ELSE
            PRINT "other";
    END SELECT
    PRINT
END SUB
