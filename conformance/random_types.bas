' RANDOM and BINARY files and TYPEs: a record is the elements' bytes with no padding (STRING * n, nested TYPEs, arrays of elements); TYPE elements, array elements and arrays of a TYPE as targets
$CONSOLE:ONLY
ON ERROR GOTO bad
TYPE Inner
    c AS STRING * 3
    w AS _UNSIGNED INTEGER
END TYPE
TYPE Rec
    b AS _BYTE
    n AS INTEGER
    l AS LONG
    s AS STRING * 5
    d AS DOUBLE
    f AS SINGLE
    k(1 TO 3) AS INTEGER
    t AS Inner
    q AS _INTEGER64
    u(2) AS Inner
END TYPE
DIM r AS Rec, r2 AS Rec, rs(3) AS Rec, ins(2) AS Inner, ns(4) AS INTEGER
r.b = -1: r.n = 513: r.l = 65536 + 2: r.s = "hey": r.d = 0.5: r.f = -1
r.k(1) = 1: r.k(2) = 2: r.k(3) = 3: r.t.c = "abcd": r.t.w = 65535: r.q = -2
r.u(0).c = "u0": r.u(0).w = 10: r.u(1).c = "u1": r.u(2).w = 12
OPEN "rt.dat" FOR RANDOM AS #1 LEN = 64
PUT #1, 1, r: PRINT LOF(1); LOC(1); SEEK(1)
PUT #1, , r.t: PRINT LOF(1); LOC(1); SEEK(1)
rs(2).n = 7: rs(2).s = "rs2": PUT #1, 3, rs(2): PRINT LOF(1); LOC(1); SEEK(1)
PUT #1, 4, r.k(2): PRINT LOF(1); LOC(1); SEEK(1)
PUT #1, 5, r.s: PRINT LOF(1); LOC(1); SEEK(1)
PUT #1, 6, r.u(1): PRINT LOF(1); LOC(1); SEEK(1)
ns(3) = 999: PUT #1, 7, ns(3): PRINT LOF(1); LOC(1); SEEK(1)
CLOSE #1
dump "rt.dat"

OPEN "rt.dat" FOR RANDOM AS #1 LEN = 64
GET #1, 1, r2
PRINT r2.b; r2.n; r2.l; "["; r2.s; "]"; r2.d; r2.f; r2.k(1); r2.k(2); r2.k(3); "["; r2.t.c; "]"; r2.t.w; r2.q
PRINT "["; r2.u(0).c; "]"; r2.u(0).w; "["; r2.u(1).c; "]"; r2.u(1).w; "["; r2.u(2).c; "]"; r2.u(2).w; LOC(1); SEEK(1)
GET #1, , ins(1): PRINT "["; ins(1).c; "]"; ins(1).w; LOC(1); SEEK(1)
GET #1, , rs(1): PRINT rs(1).n; "["; rs(1).s; "]"; LOC(1); SEEK(1)
GET #1, , r2.n: PRINT r2.n; LOC(1); SEEK(1)
GET #1, , r2.s: PRINT "["; r2.s; "]"; LOC(1); SEEK(1)
GET #1, , r2.t: PRINT "["; r2.t.c; "]"; r2.t.w; LOC(1); SEEK(1)
GET #1, , ns(0): PRINT ns(0); LOC(1); SEEK(1)
GET #1, 7, r2.u(2).w: PRINT r2.u(2).w; LOC(1); SEEK(1)
GET #1, 7, r2.k(3): PRINT r2.k(3); LOC(1); SEEK(1)
' a record past the end: zeros everywhere
GET #1, 9, r2: PRINT r2.b; r2.n; "["; r2.s; "]"; LEN(r2.s); r2.t.w; r2.q; LOC(1); SEEK(1); EOF(1)
CLOSE #1
' a TYPE longer than the record: 59
OPEN "rt.dat" FOR RANDOM AS #1 LEN = 6
PUT #1, 1, r: PRINT LOF(1); LOC(1); SEEK(1)
GET #1, 1, r2: PRINT r2.b; LOC(1); SEEK(1)
PUT #1, 1, r.t: PRINT LOF(1); LOC(1); SEEK(1)
CLOSE #1
KILL "rt.dat"
' BINARY: the same bytes at a byte position
OPEN "rt.dat" FOR BINARY AS #1
PUT #1, 3, r.t: PRINT LOF(1); LOC(1); SEEK(1)
PUT #1, , r.u(0): PRINT LOF(1); LOC(1); SEEK(1)
GET #1, 1, ins(2): PRINT "["; ins(2).c; "]"; ins(2).w; LOC(1); SEEK(1)
GET #1, , ins(2): PRINT "["; ins(2).c; "]"; ins(2).w; LOC(1); SEEK(1); EOF(1)
CLOSE #1
dump "rt.dat"
KILL "rt.dat"
PRINT "end"
SYSTEM
bad:
PRINT " ->"; ERR
RESUME NEXT

SUB dump (f$)
    t$ = _READFILE$(f$)
    PRINT LEN(t$); ":";
    FOR k = 1 TO LEN(t$)
        PRINT " "; RIGHT$("0" + HEX$(ASC(MID$(t$, k, 1))), 2);
    NEXT
    PRINT
END SUB
