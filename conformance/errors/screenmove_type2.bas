' expect: conformance/errors/screenmove_type2.bas:7: error: User defined types in expressions are invalid
$CONSOLE:ONLY
TYPE TT
    a AS LONG
END TYPE
DIM t AS TT
_SCREENMOVE 1, t
SYSTEM
