' SELECT EVERYCASE under ON ERROR: an error in the selector or in a CASE expression, and CASE ELSE after a CASE entered through an error
$CONSOLE:ONLY
ON ERROR GOTO handler
DIM a(3) AS INTEGER, i AS INTEGER
a(0) = 2: a(1) = 1
SELECT EVERYCASE a(9)
    CASE 2
        PRINT "sel two"
    CASE IS > 1
        PRINT "sel >1"
    CASE ELSE
        PRINT "sel else"
END SELECT
i = 7
SELECT EVERYCASE i
    CASE a(8)
        PRINT "case a(8)"
    CASE 7
        PRINT "case 7"
    CASE ELSE
        PRINT "case else"
END SELECT
i = 5
SELECT EVERYCASE i
    CASE 1, a(-1)
        PRINT "only error"
    CASE ELSE
        PRINT "else after error"
END SELECT
SYSTEM

handler:
PRINT "error"; ERR
RESUME NEXT
