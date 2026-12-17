' DIM AS type list in a SUB and a FUNCTION: local variables and arrays, fresh on every call
$CONSOLE:ONLY
DIM AS LONG a, b
a = 100: b = 200
s
s
PRINT f(3); f(4)
PRINT a; b
SYSTEM

SUB s
    DIM AS LONG a, b(2)
    DIM AS _UNSIGNED LONG c, d
    DIM AS STRING * 3 e, g
    a = a + 1: b(2) = b(2) + 2: c = c - 1: d = 4000000000
    e = e + "z": g = "long"
    PRINT a; b(2); c; d; "["; e; "]["; g; "]"
END SUB

FUNCTION f& (n AS LONG)
    DIM AS LONG t, u(1 TO n)
    t = n * 2: u(n) = t + 1
    f& = u(n) + UBOUND(u)
END FUNCTION
