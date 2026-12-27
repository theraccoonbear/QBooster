' expect: conformance/errors/screenmove_type1.bas:7: error: User defined types in expressions are invalid
$CONSOLE:ONLY
TYPE TT
    a AS LONG
END TYPE
DIM t AS TT
_SCREENMOVE t, 1
SYSTEM
