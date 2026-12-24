' ASC statement inside SUBs and FUNCTIONs: a string parameter (by reference), a SHARED and a STATIC string, a single-line IF, a loop, LET-less nesting with the ASC function
$CONSOLE:ONLY
DIM SHARED g AS STRING
DIM s AS STRING, i AS LONG
g = "global"
s = "hello"
flip s
PRINT s
flip g
PRINT g
PRINT upper$("mixed Case 123")
FOR i = 1 TO LEN(s)
    ASC(s, i) = ASC(s, i) XOR 32
NEXT
PRINT s
IF i > 3 THEN ASC(s, 1) = 42 ELSE ASC(s, 1) = 43
PRINT s
IF i < 3 THEN ASC(s, 1) = 42 ELSE ASC(s, 1) = 43
PRINT s
st
st
st
SYSTEM

SUB flip (t AS STRING)
    ASC(t, 1) = ASC(t, 1) - 32
    ASC(t) = ASC(t) + 1
    g = g + "!"
    ASC(g, 2) = 79
END SUB

FUNCTION upper$ (t AS STRING)
    DIM r AS STRING, j AS LONG
    r = t
    FOR j = 1 TO LEN(r)
        IF ASC(r, j) >= 97 AND ASC(r, j) <= 122 THEN ASC(r, j) = ASC(r, j) - 32
    NEXT
    upper$ = r
END FUNCTION

SUB st
    STATIC z AS STRING, n AS LONG
    IF n = 0 THEN z = "static"
    n = n + 1
    ASC(z, n) = 48 + n
    PRINT z
END SUB
