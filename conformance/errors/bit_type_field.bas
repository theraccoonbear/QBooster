' expect: conformance/errors/bit_type_field.bas:4: error: Cannot use _BIT inside user defined types
$CONSOLE:ONLY
TYPE t
    a AS _BIT
END TYPE
SYSTEM
