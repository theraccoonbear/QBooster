' expect: conformance/errors/resetbit_type_value.bas:7: error: User defined types in expressions are invalid
$CONSOLE:ONLY
TYPE TT
    a AS LONG
END TYPE
DIM t AS TT
PRINT _RESETBIT(t, 1)
SYSTEM
