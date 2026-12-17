' expect: conformance/errors/define_type_udt.bas:6: error: Cannot convert type (T) to symbol
$CONSOLE:ONLY
TYPE t
    a AS LONG
END TYPE
_DEFINE S AS t
SYSTEM
