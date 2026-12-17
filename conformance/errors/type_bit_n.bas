' expect: conformance/errors/type_bit_n.bas:5: error: Cannot use _BIT inside user defined types
$CONSOLE:ONLY
TYPE Flags
    n AS INTEGER
    a AS _BIT * 4
END TYPE
DIM f AS Flags
PRINT f.n
SYSTEM
