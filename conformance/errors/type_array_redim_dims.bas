' expect: conformance/errors/type_array_redim_dims.bas:7: error: Cannot change the number of elements an array has!
$CONSOLE:ONLY
TYPE T
    a(0 TO 3) AS LONG
END TYPE
DIM t(2) AS T
REDIM t(1).a(0 TO 1, 0 TO 1)
SYSTEM
