' _MEM fields of unallocated and empty arrays, whole-value assignment, and field comparisons; no addresses printed
$CONSOLE:ONLY
DIM m AS _MEM, n AS _MEM, z AS _MEM
DIM l AS LONG
l = 1
m = _MEM(l)
n = m
PRINT n.SIZE; n.TYPE; n.ELEMENTSIZE; n.IMAGE; n.SOUND
PRINT m.OFFSET = n.OFFSET; m.SIZE = n.SIZE
PRINT "zero"; z.SIZE; z.TYPE; z.ELEMENTSIZE; z.IMAGE; z.SOUND; z.OFFSET
n = z
PRINT "copy zero"; n.SIZE; n.OFFSET
PRINT "exists"; _MEMEXISTS(m); _MEMEXISTS(n); _MEMEXISTS(z)
DIM p(3) AS _MEM
PRINT "array of"; p(2).SIZE; p(2).OFFSET
p(2) = m
PRINT "array of set"; p(2).SIZE; p(2).TYPE; p(2).OFFSET = m.OFFSET
PRINT _MEMGET(p(2), p(2).OFFSET, LONG)
SYSTEM
