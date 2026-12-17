' expect: conformance/errors/type_array_redim_scalar.bas:7: error: Expected array-name
$CONSOLE:ONLY
TYPE T
    x AS LONG
END TYPE
DIM t AS T
REDIM t.x(3)
SYSTEM
