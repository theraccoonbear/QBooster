' expect: conformance/errors/type_array_mem_varstr.bas:7: error: _MEM cannot reference variable-length strings
$CONSOLE:ONLY
TYPE T
    s(1 TO 3) AS STRING
END TYPE
DIM t AS T, m AS _MEM
m = _MEM(t.s)
SYSTEM
