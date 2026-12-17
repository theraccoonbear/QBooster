' expect: conformance/errors/type_array_redim_count.bas:7: error: Cannot change the number of elements an array has!
$CONSOLE:ONLY
TYPE T
    a(0 TO 3) AS LONG
END TYPE
DIM t AS T
REDIM t.a(0 TO 4)
SYSTEM
