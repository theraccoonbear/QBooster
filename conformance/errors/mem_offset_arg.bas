' expect: conformance/errors/mem_offset_arg.bas:4: error: _MEM(offset, size) needs an _OFFSET value first
$CONSOLE:ONLY
DIM m AS _MEM
m = _MEM(5, 8)
