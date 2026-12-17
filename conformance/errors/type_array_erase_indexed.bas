' expect: conformance/errors/type_array_erase_indexed.bas:7: error: Incorrect number of arguments
$CONSOLE:ONLY
TYPE T
    a(0 TO 3) AS LONG
END TYPE
DIM t AS T
ERASE t.a(1)
SYSTEM
