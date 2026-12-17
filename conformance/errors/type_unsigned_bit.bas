' expect: conformance/errors/type_unsigned_bit.bas:5: error: Cannot use _BIT inside user defined types
$CONSOLE:ONLY
TYPE Flags
    n AS INTEGER
    a AS _UNSIGNED _BIT
END TYPE
DIM f AS Flags
PRINT f.n
SYSTEM
