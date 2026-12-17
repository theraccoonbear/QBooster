' expect: conformance/errors/mem_type_nested.bas:12: error: _MEM of TYPE INNER is not supported: element 'D' starts at byte 1 of qb64pe's packed layout, not a multiple of 8, so the C layout differs
$CONSOLE:ONLY
TYPE Inner
    b AS _BYTE
    d AS DOUBLE
END TYPE
TYPE Outer
    l AS LONG
    n AS Inner
END TYPE
DIM o AS Outer, m AS _MEM
m = _MEM(o)
SYSTEM
