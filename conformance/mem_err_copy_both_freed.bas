' _MEMCOPY between two freed blocks: error 313, fatal
' fatal: Source and destination memory have been freed
$CONSOLE:ONLY
DIM m AS _MEM, n AS _MEM, u AS _MEM, l AS LONG
DIM a(1 TO 4) AS LONG, b(1 TO 4) AS LONG
l = 1
m = _MEM(a())
n = _MEM(b())
PRINT "before"
m = _MEMNEW(8): n = _MEMNEW(8): _MEMFREE m: _MEMFREE n
_MEMCOPY m, m.OFFSET, 4 TO n, n.OFFSET
PRINT "not reached"
SYSTEM
