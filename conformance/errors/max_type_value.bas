' expect: conformance/errors/max_type_value.bas:7: error: Expected numeric argument
$CONSOLE:ONLY
TYPE TT
    a AS LONG
END TYPE
DIM t AS TT
PRINT _MAX(1, t)
SYSTEM
