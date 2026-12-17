' expect: conformance/errors/mem_type_varstr.bas:8: error: _MEM of TYPE T is not supported: element 'S' is a variable-length STRING
$CONSOLE:ONLY
TYPE T
    l AS LONG
    s AS STRING
END TYPE
DIM t AS T, m AS _MEM
m = _MEM(t)
SYSTEM
