' The order in which qb64pe evaluates the subscripts and operands of statements that take the address of an array element (docs/adr/1822-element-address-last.md)
$CONSOLE:ONLY
DEFLNG A-Z
TYPE t
    n AS LONG
    s AS STRING
    f AS STRING * 6
    w(4) AS LONG
    k(3) AS LONG
END TYPE
TYPE q8
    n AS LONG
    w(3) AS LONG
END TYPE
TYPE pq
    n AS LONG
    d AS DOUBLE
END TYPE
TYPE tm
    n AS LONG
    m AS _MEM
END TYPE
DIM SHARED lg$, im2
REDIM a(9) AS LONG, g2(9, 9) AS LONG, s(9) AS STRING, x(9) AS STRING * 6, r(9) AS t, e8(9) AS q8, mm(3) AS _MEM, d(9) AS DOUBLE, u(300) AS LONG, p(9) AS pq, ru(9) AS tm
DIM dd AS DOUBLE, ev AS q8
DIM mb AS _MEM: mb = _MEMNEW(64)
FOR i = 0 TO 3: mm(i) = mb: NEXT
FOR i = 0 TO 9: s(i) = "abcdef": x(i) = "ABCDEF": NEXT
im = _NEWIMAGE(64, 64, 32): _DEST im: _SOURCE im: im2 = im
OPEN "elem_ref_order.txt" FOR OUTPUT AS #1: FOR i = 1 TO 9: PRINT #1, "11,22,33,44": NEXT: CLOSE #1
OPEN "elem_ref_order.txt" FOR INPUT AS #1: OPEN "elem_ref_order.bin" FOR BINARY AS #2: OPEN "elem_ref_order.rnd" FOR RANDOM AS #3 LEN = 32
SWAP a(t(1)), a(t(2)): l "swap"
SWAP s(t(1)), s(t(2)): l "swaps"
SWAP r(t(1)).w(t(2)), a(t(3)): l "swapm"
MID$(s(t(1)), t(2), t(3)) = g$(4): l "mid"
MID$(x(t(1)), t(2)) = g$(4): l "midx"
LSET s(t(1)) = g$(2): l "lset"
RSET x(t(1)) = g$(2): l "rset"
ASC(s(t(1)), t(2)) = t(3): l "asc"
LINE INPUT #t(1), s(t(2)): l "line"
INPUT #t(1), a(t(2)), s(t(3)), r(t(4)).n: l "input"
GET #t(2), t(1), a(t(3)): l "get"
GET #t(2), t(1), s(t(3)): l "gets"
GET #t(2), t(1), x(t(3)): l "getx"
GET #t(2), t(1), r(t(3)).w(t(1)): l "getm"
PUT #t(2), t(1), a(t(3)): l "put"
PUT #t(2), t(1), s(t(3)): l "puts"
PUT #t(2), t(1), x(t(3)): l "putx"
FIELD #t(3), t(4) AS s(t(1)), t(5) AS s(t(2)): l "field"
GET (t(1), t(2))-(t(3), t(4)), a(t(0)): l "gget"
GET (t(1), t(2))-(t(3), t(4)), a(t(0)), t(5): l "gget2"
PUT (t(1), t(2)), a(t(0)), PSET: l "gput"
PUT (t(1), t(2)), a(t(0)), _CLIP PSET, t(5): l "gput2"
_MEMGET mb, mb.OFFSET + t(0), a(t(3)): l "memget"
_MEMGET mm(t(1)), mb.OFFSET + t(0), a(t(3)): l "memget2"
_MEMGET mb, mb.OFFSET + t(0), r(t(3)).w(t(1)): l "memgetm"
_MEMPUT mb, mb.OFFSET + t(0), a(t(3)): l "memput"
_MEMPUT mm(t(1)), mb.OFFSET + t(0), a(t(3)): l "memput2"
_MEMPUT mb, mb.OFFSET + t(0), t(3) AS LONG: l "memputas"
_MEMFILL mb, mb.OFFSET + t(0), t(4), a(t(3)): l "memfill"
_MEMFILL mb, mb.OFFSET + t(0), t(4), t(3) AS LONG: l "memfillas"
_MEMCOPY mb, mb.OFFSET + t(0), t(4) TO mb, mb.OFFSET + t(8): l "memcopy"
_MEMCOPY mm(t(1)), mb.OFFSET + t(0), t(4) TO mm(t(2)), mb.OFFSET + t(8): l "memcopy2"
z = _MEMGET(mm(t(1)), mb.OFFSET + t(0), LONG): l "memgetf"
DIM m2 AS _MEM
m2 = _MEM(g2(t(1), t(2))): l "mem"
m2 = _MEM(e8(t(1)).n): l "memn"
m2 = _MEM(e8(t(1)).w): l "memw"
m2 = _MEM(e8(t(1)).w(t(2))): l "memw2"
g2(t(1), t(2)) = t(3): l "a2"
g2(t(1), t(2)) = 5: l "a2c"
z = g2(t(1), t(2)): l "r2"
r(t(1)).w(t(2)) = t(3): l "am"
z = r(t(1)).w(t(2)): l "rm"
r(t(1)).w(t(2)) = r(t(3)).w(t(4)): l "mm"
s(t(1)) = s(t(2)) + s(t(3)): l "sadd"
READ g2(t(1), t(2)), r(t(3)).w(t(1)), s(t(4)): l "read"
CALL five(s(t(1)), g2(t(2), t(3)), r(t(1)).w(t(2))): l "sub"
CALL five(x(t(1)), g2(t(2), t(3)), 3): l "subx"
_MEMGET mm(t(1)), mb.OFFSET + t(0), dd: l "g dbl"
_MEMPUT mm(t(1)), mb.OFFSET + t(0), 5 AS LONG: l "p as"
_MEMPUT mm(t(1)), mb.OFFSET + t(0), t(3) AS LONG: l "p as f"
_MEMPUT mm(t(1)), mb.OFFSET + t(0), t(3) AS DOUBLE: l "p as d"
_MEMPUT mm(t(1)), mb.OFFSET + t(0), dd: l "p dbl"
_MEMFILL mm(t(1)), mb.OFFSET + t(0), t(4), t(3) AS LONG: l "f as"
_MEMFILL mm(t(1)), mb.OFFSET + t(0), t(4), a(t(3)): l "f var"
z = _MEMGET(mm(t(1)), mb.OFFSET + t(0), DOUBLE): l "gf dbl"
z = _MEMEXISTS(mm(t(1))): l "ex"
m2 = _MEM(a(t(1))): l "a"
m2 = _MEM(a(1)): l "a1"
m2 = _MEM(ev.w(t(1))): l "v.w()"
m2 = _MEM(e8(t(1)).w(1)): l "e.w(1)"
m2 = _MEM(e8(1).w(t(1))): l "e(1).w()"
m2 = _MEM(e8(t(1)).w(t(2))): l "e.w()"
z = _OFFSET(a(t(1))): l "off"
z = _OFFSET(e8(t(1)).w(t(2))): l "offm"
SWAP p(t(1)), p(t(2)): l "swapu"
SWAP r(t(1)), r(t(2)): l "swapr"
SWAP mm(t(1)), mm(t(2)): l "swapmem"
SWAP ru(t(1)).m, mm(t(2)): l "swapmemm"
mm(t(1)) = mm(t(2)): l "mem="
mm(t(1)) = _MEMNEW(t(8)): l "mem=new"
ru(t(1)).m = mm(t(2)): l "memm="
ru(t(1)).m = _MEMNEW(t(16)): l "memm=new"
ru(t(1)) = ru(t(2)): l "typemem="
im8 = _NEWIMAGE(8, 8, 256): _DEST im8: PALETTE USING u(t(1)): l "palu"
SYSTEM
DATA 1,2,3,4,5
SUB l (n$)
    _DEST _CONSOLE: PRINT n$; ":"; lg$: _DEST im2
    lg$ = ""
END SUB
FUNCTION t (n)
    lg$ = lg$ + STR$(n)
    t = n
END FUNCTION
FUNCTION g$ (n)
    lg$ = lg$ + STR$(n)
    g$ = "g" + STR$(n)
END FUNCTION
SUB five (p$, m, k)
    p$ = p$ + "+": m = m + 1: k = k + 1
END SUB
