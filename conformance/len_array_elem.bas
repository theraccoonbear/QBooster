' Probes LEN of an element of a numeric, STRING * n and variable-length STRING array, and whether the subscript is evaluated
$CONSOLE:ONLY
DIM b(3) AS _BYTE, i(3) AS INTEGER, l(3) AS LONG, q(3) AS _INTEGER64, ul(3) AS _UNSIGNED LONG
DIM s(3) AS SINGLE, d(3) AS DOUBLE, f(3) AS _FLOAT, o(3) AS _OFFSET
DIM fs(3) AS STRING * 5, vs(3) AS STRING
REDIM dyn(2, 2) AS DOUBLE
PRINT LEN(b(1)); LEN(i(1)); LEN(l(1)); LEN(q(1)); LEN(ul(1)); LEN(s(1)); LEN(d(1)); LEN(f(1)); LEN(o(1))
PRINT LEN(fs(2)); LEN(dyn(1, 2))
vs(1) = "abc": fs(1) = "x"
PRINT LEN(vs(1)); LEN(vs(2)); LEN(fs(1))
ON ERROR GOTO handler
PRINT LEN(l(50)); LEN(fs(-1)); LEN(l(Pick(2)))
PRINT LEN(vs(Pick(1)))
PRINT LEN(vs(50))
PRINT "done"
SYSTEM

handler:
PRINT "error"; ERR
RESUME NEXT

FUNCTION Pick (n)
    PRINT "Pick called"
    Pick = n
END FUNCTION
