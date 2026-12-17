' expect: conformance/errors/type_bit.bas:4: error: Cannot use _BIT inside user defined types
$CONSOLE:ONLY
TYPE Flags
    a AS _BIT
    n AS INTEGER
END TYPE
DIM f AS Flags
PRINT LEN(f)
SYSTEM
