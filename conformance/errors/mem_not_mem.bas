' expect: conformance/errors/mem_not_mem.bas:4: error: _MEMEXISTS needs a _MEM variable
$CONSOLE:ONLY
DIM l AS LONG
l = _MEMEXISTS(l)
