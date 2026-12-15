' _MEMNEW, _MEMFREE and _MEMEXISTS: lifetimes, copies of a block, double free semantics via the exists test, zero-size blocks
$CONSOLE:ONLY
DIM m AS _MEM, n AS _MEM, z AS _MEM
m = _MEMNEW(32)
PRINT "new"; m.SIZE; m.TYPE; m.ELEMENTSIZE; m.IMAGE; m.SOUND; m.OFFSET <> 0; _MEMEXISTS(m)
n = m
PRINT "copy"; _MEMEXISTS(n); n.SIZE
_MEMPUT m, m.OFFSET, 77 AS LONG
PRINT _MEMGET(n, n.OFFSET, LONG)
_MEMFREE m
PRINT "freed"; _MEMEXISTS(m); _MEMEXISTS(n); m.SIZE; n.SIZE
z = _MEMNEW(0)
PRINT "zero"; z.SIZE; z.TYPE; z.OFFSET <> 0; _MEMEXISTS(z)
DIM p(1 TO 3) AS _MEM, k AS LONG
FOR k = 1 TO 3
    p(k) = _MEMNEW(k * 8)
    _MEMPUT p(k), p(k).OFFSET, k * 100 AS LONG
NEXT
FOR k = 1 TO 3
    PRINT p(k).SIZE; _MEMGET(p(k), p(k).OFFSET, LONG); _MEMEXISTS(p(k))
NEXT
_MEMFREE p(2)
PRINT _MEMEXISTS(p(1)); _MEMEXISTS(p(2)); _MEMEXISTS(p(3))
_MEMFREE p(1)
_MEMFREE p(3)
PRINT "none"; _MEMEXISTS(p(1)); _MEMEXISTS(p(3))
DIM l AS LONG
l = 9
m = _MEM(l)
n = m
_MEMFREE m
PRINT "var block"; _MEMEXISTS(m); _MEMEXISTS(n); l
SYSTEM
