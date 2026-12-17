' Probes LEN of an array element of a TYPE: static, dynamic (REDIM) and two-dimensional arrays, and whether the subscript is evaluated
$CONSOLE:ONLY
TYPE Rec
    a AS INTEGER
    b AS DOUBLE
    c AS _BYTE
END TYPE
DIM s(5) AS Rec
DIM t(1 TO 2, 3) AS Rec
REDIM d(0) AS Rec
PRINT LEN(s(0)); LEN(s(5)); LEN(t(2, 3)); LEN(d(0))
REDIM d(10) AS Rec
i = 7
PRINT LEN(d(i)); LEN(s(i - 3))
ON ERROR GOTO handler
PRINT LEN(s(99)); LEN(d(-4))
PRINT LEN(s(Pick(2)))
PRINT "done"
SYSTEM

handler:
PRINT "error"; ERR
RESUME NEXT

FUNCTION Pick (n)
    PRINT "Pick called"
    Pick = n
END FUNCTION
