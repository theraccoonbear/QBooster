' expect: conformance/errors/bit_type_as_list.bas:4: error: Cannot use _BIT inside user defined types
$CONSOLE:ONLY
TYPE t
    AS _UNSIGNED _BIT * 3 a, b
END TYPE
SYSTEM
