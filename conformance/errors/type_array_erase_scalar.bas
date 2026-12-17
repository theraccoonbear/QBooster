' expect: conformance/errors/type_array_erase_scalar.bas:7: error: Undefined array passed to ERASE
$CONSOLE:ONLY
TYPE T
    x AS LONG
END TYPE
DIM t AS T
ERASE t.x
SYSTEM
