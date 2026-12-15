' _MEM locks: a block of a SUB local ends with the SUB, an array block ends with ERASE or REDIM, module variables and static arrays persist
$CONSOLE:ONLY
DIM SHARED g AS _MEM, h AS _MEM
DIM SHARED sa(1 TO 3) AS LONG
REDIM da(1 TO 3) AS LONG
DIM m AS _MEM, n AS _MEM, x AS LONG
x = 4
m = _MEM(x)
PRINT "module var"; _MEMEXISTS(m)
Keep
PRINT "after sub"; _MEMEXISTS(g); _MEMEXISTS(h); h.SIZE
PRINT "fn"; Peeker&(3); _MEMEXISTS(g)
g = _MEM(sa())
PRINT "static array"; _MEMEXISTS(g); g.SIZE
n = _MEM(da())
PRINT "dyn array"; _MEMEXISTS(n); n.SIZE
REDIM da(1 TO 5) AS LONG
PRINT "redim"; _MEMEXISTS(n); n.SIZE
m = _MEM(da())
PRINT "new block"; _MEMEXISTS(m); m.SIZE
ERASE da
PRINT "erase"; _MEMEXISTS(m)
REDIM da(1 TO 2) AS LONG
PRINT "after erase"; _MEMEXISTS(m)
m = _MEM(da())
PRINT "redim again"; _MEMEXISTS(m); m.SIZE
_MEMFREE m
PRINT "memfree array"; _MEMEXISTS(m); LBOUND(da); UBOUND(da)
ERASE sa
PRINT "erase static"; _MEMEXISTS(g)
Caller
SYSTEM

SUB Keep
    DIM z AS LONG, arr(1 TO 2) AS INTEGER
    z = 3
    g = _MEM(z)
    h = _MEM(arr())
    PRINT "in sub"; _MEMEXISTS(g); _MEMEXISTS(h); g.SIZE; h.SIZE
END SUB

FUNCTION Peeker& (n AS LONG)
    DIM w(1 TO 5) AS LONG, mm AS _MEM
    w(n) = 321
    mm = _MEM(w())
    Peeker& = _MEMGET(mm, mm.OFFSET + (n - 1) * 4, LONG)
END FUNCTION

SUB Caller
    DIM q AS LONG, mq AS _MEM
    q = 5
    mq = _MEM(q)
    Inner mq
    PRINT "caller"; _MEMEXISTS(mq); _MEMGET(mq, mq.OFFSET, LONG)
END SUB

SUB Inner (k AS _MEM)
    _MEMPUT k, k.OFFSET, 6 AS LONG
    PRINT "inner"; _MEMEXISTS(k)
END SUB
