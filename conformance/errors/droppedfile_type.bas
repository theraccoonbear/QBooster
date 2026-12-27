' expect: conformance/errors/droppedfile_type.bas:7: error: User defined types in expressions are invalid
$CONSOLE:ONLY
TYPE TT
    a AS LONG
END TYPE
DIM t AS TT
PRINT _DROPPEDFILE$(t)
SYSTEM
