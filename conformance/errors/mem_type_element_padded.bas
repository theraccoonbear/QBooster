' expect: conformance/errors/mem_type_element_padded.bas:12: error: _MEM of TYPE OUTER is not supported: element 'N' starts at byte 2 of qb64pe's packed layout, not a multiple of 4, so the C layout differs
$CONSOLE:ONLY
TYPE Inner
    a AS LONG
    b AS LONG
END TYPE
TYPE Outer
    i AS INTEGER
    n AS Inner
END TYPE
DIM o AS Outer, m AS _MEM
m = _MEM(o.n)
SYSTEM
