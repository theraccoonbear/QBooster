' STATIC AS type list in a SUB and a FUNCTION: every name keeps its value across calls
$CONSOLE:ONLY
s
s
s
PRINT f; f; f
SYSTEM

SUB s
    STATIC AS INTEGER n, m(2)
    STATIC AS _UNSIGNED LONG u
    STATIC AS STRING * 3 t, w
    STATIC AS STRING v
    n = n + 1: m(2) = m(2) + 2: u = u - 1: t = t + "a": w = "xyzw": v = v + "b"
    PRINT n; m(2); u; "["; t; "]["; w; "]["; v; "]"
END SUB

FUNCTION f%
    STATIC AS INTEGER k, j(1 TO 2)
    k = k + 1: j(2) = j(2) + k
    f% = j(2)
END FUNCTION
