' expect: conformance/errors/val_type_udt.bas:6: error: Cannot convert type (T) to symbol
$CONSOLE:ONLY
TYPE t
    a AS LONG
END TYPE
PRINT VAL("1", t)
SYSTEM
