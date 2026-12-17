' expect: conformance/errors/type_array_redim_const.bas:8: error: TYPE member array bounds must be constant
$CONSOLE:ONLY
TYPE T
    a(0 TO 3) AS LONG
END TYPE
DIM t AS T
n = 3
REDIM t.a(0 TO n)
SYSTEM
