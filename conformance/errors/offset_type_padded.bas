' expect: conformance/errors/offset_type_padded.bas:8: error: _OFFSET of TYPE T is not supported: element 'D' starts at byte 4 of qb64pe's packed layout, not a multiple of 8, so the C layout differs
$CONSOLE:ONLY
TYPE T
    l AS LONG
    d AS DOUBLE
END TYPE
DIM t AS T
PRINT _OFFSET(t) > 0
SYSTEM
