' expect: conformance/errors/getput_float_type.bas:12: error: GET of _FLOAT is not supported (qb64pe's _FLOAT is 32 bytes wide)
$CONSOLE:ONLY
TYPE Inner
    f AS _FLOAT
END TYPE
TYPE Outer
    n AS INTEGER
    i AS Inner
END TYPE
DIM o AS Outer
OPEN "x" FOR BINARY AS #1
GET #1, , o
