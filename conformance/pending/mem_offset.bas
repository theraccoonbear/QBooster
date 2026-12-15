' _MEM(_OFFSET, size): a block over an existing address, no security; _OFFSET(var) as its start
$CONSOLE:ONLY
DIM a(1 TO 4) AS LONG, o AS _OFFSET, m AS _MEM, b AS _MEM
a(1) = 10: a(2) = 20: a(3) = 30: a(4) = 40
o = _OFFSET(a(2))
m = _MEM(o, 8)
PRINT m.SIZE; m.TYPE; m.ELEMENTSIZE; m.IMAGE; m.SOUND; m.OFFSET = o; _MEMEXISTS(m)
PRINT _MEMGET(m, m.OFFSET, LONG); _MEMGET(m, m.OFFSET + 4, LONG)
_MEMPUT m, m.OFFSET + 4, 99 AS LONG
PRINT a(3)
_MEMFREE m
PRINT _MEMEXISTS(m); a(3)
b = _MEM(o, 0)
PRINT b.SIZE; _MEMEXISTS(b)
SYSTEM
