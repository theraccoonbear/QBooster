' A.B is a TYPE member when A is a TYPE variable visible in the scope (module, DIM SHARED, SUB local, parameter, SHARED statement, array of a TYPE) and one dotted name otherwise
$CONSOLE:ONLY
TYPE pt
    x AS LONG
    y AS LONG
END TYPE
TYPE sgm
    a AS pt
    b AS pt
END TYPE
DIM p AS pt
DIM SHARED sp AS pt
DIM arr(2) AS pt
DIM s AS sgm
p.x = 1: p.y = 2
sp.x = 10
arr(1).x = 5
s.b.y = 9
PRINT p.x; p.y; sp.x; arr(1).x; s.b.y; s.a.x
Show
PRINT p.x; sp.x
Take p
PRINT p.x; p.y
Shared1
PRINT p.x
Fuse 4
DIM q AS pt: q.x = 3
PRINT q.x
SYSTEM

SUB Show
    DIM lp AS pt
    lp.x = 20
    p.x = 77
    sp.x = sp.x + 1
    PRINT lp.x; p.x; sp.x
END SUB

SUB Take (pp AS pt)
    pp.x = pp.x + 100
    pp.y = pp.y + 100
END SUB

SUB Shared1
    SHARED p AS pt
    p.x = p.x + 1000
END SUB

SUB Fuse (pq AS LONG)
    pq.z = pq + 1
    PRINT pq.z
END SUB
