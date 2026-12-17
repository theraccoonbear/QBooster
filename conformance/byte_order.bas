' Probes the bytes of numbers a program sees: PUT and GET of every numeric type and of a TYPE in a BINARY file, and _MEMPUT, _MEMGET, _MEMFILL and _MEMCOPY across _MEMNEW, variable, array and image blocks
$CONSOLE:ONLY
TYPE Rec
    i AS INTEGER
    a(1 TO 2) AS LONG
    d AS DOUBLE
    s AS STRING * 3
    u AS _UNSIGNED INTEGER
END TYPE
DIM b AS _BYTE, ub AS _UNSIGNED _BYTE, i AS INTEGER, ui AS _UNSIGNED INTEGER
DIM l AS LONG, ul AS _UNSIGNED LONG, q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64
DIM s AS SINGLE, d AS DOUBLE, o AS _OFFSET, uo AS _UNSIGNED _OFFSET
DIM r AS Rec, r2 AS Rec
DIM f AS STRING, k AS LONG, n AS LONG
DIM m AS _MEM, m2 AS _MEM, mi AS _MEM
DIM la(1 TO 2) AS LONG, ia(1 TO 4) AS INTEGER, img AS LONG

f = "byte_order.tmp"
OPEN f FOR OUTPUT AS #1: CLOSE #1
OPEN f FOR BINARY AS #1
b = -2: ub = 200: i = -300: ui = 60000: l = &H11223344: ul = 4000000000
q = &H0102030405060708: uq = 18000000000000000000~&&: s = -2.5: d = 1 / 3
o = -5: uo = 70000
PUT #1, , b: PUT #1, , ub: PUT #1, , i: PUT #1, , ui: PUT #1, , l: PUT #1, , ul
PUT #1, , q: PUT #1, , uq: PUT #1, , s: PUT #1, , d: PUT #1, , o: PUT #1, , uo
r.i = &H0102: r.a(1) = &H03040506: r.a(2) = -1: r.d = -0.25: r.s = "xyz": r.u = &HFEDC
PUT #1, , r
n = LOF(1)
PRINT n;
SEEK #1, 1
FOR k = 1 TO n
    GET #1, , ub
    PRINT RIGHT$("0" + HEX$(ub), 2);
NEXT
PRINT
b = 0: ub = 0: i = 0: ui = 0: l = 0: ul = 0: q = 0: uq = 0: s = 0: d = 0: o = 0: uo = 0
GET #1, 1, b: GET #1, , ub: GET #1, , i: GET #1, , ui: GET #1, , l: GET #1, , ul
GET #1, , q: GET #1, , uq: GET #1, , s: GET #1, , d: GET #1, , o: GET #1, , uo
GET #1, , r2
PRINT b; ub; i; ui; l; ul; q; uq; s; d; o; uo
PRINT r2.i; r2.a(1); r2.a(2); r2.d; r2.s; r2.u
CLOSE #1
KILL f

m = _MEMNEW(16)
_MEMPUT m, m.OFFSET, &H11223344 AS LONG
_MEMPUT m, m.OFFSET + 4, &HA1B2 AS INTEGER
_MEMPUT m, m.OFFSET + 6, 1.5 AS DOUBLE
FOR k = 0 TO 13
    PRINT RIGHT$("0" + HEX$(_MEMGET(m, m.OFFSET + k, _UNSIGNED _BYTE)), 2);
NEXT
PRINT
PRINT HEX$(_MEMGET(m, m.OFFSET + 1, LONG)); _MEMGET(m, m.OFFSET + 6, DOUBLE)
_MEMFILL m, m.OFFSET, 16, &H0A0B0C0D AS LONG
PRINT HEX$(_MEMGET(m, m.OFFSET + 2, _UNSIGNED INTEGER)); HEX$(_MEMGET(m, m.OFFSET + 12, LONG))

la(1) = &H01020304: la(2) = &H05060708
m2 = _MEM(la())
_MEMCOPY m2, m2.OFFSET + 1, 6 TO m, m.OFFSET
FOR k = 0 TO 5
    PRINT RIGHT$("0" + HEX$(_MEMGET(m, m.OFFSET + k, _UNSIGNED _BYTE)), 2);
NEXT
PRINT
m2 = _MEM(ia())
_MEMCOPY m, m.OFFSET, 6 TO m2, m2.OFFSET + 1
PRINT HEX$(ia(1)); " "; HEX$(ia(2)); " "; HEX$(ia(3)); " "; HEX$(ia(4))
_MEMFILL m2, m2.OFFSET, 8, &H1234 AS INTEGER
PRINT HEX$(ia(1)); " "; HEX$(ia(4))
_MEMFILL m2, m2.OFFSET, 8, l
PRINT HEX$(ia(1)); " "; HEX$(ia(2))
_MEMGET m2, m2.OFFSET + 1, l
PRINT HEX$(l)

img = _NEWIMAGE(2, 1, 32)
_DEST img
PSET (0, 0), _RGBA32(&H10, &H20, &H30, &H40)
PSET (1, 0), _RGBA32(&H50, &H60, &H70, &H80)
_DEST _CONSOLE
mi = _MEMIMAGE(img)
FOR k = 0 TO 7
    PRINT RIGHT$("0" + HEX$(_MEMGET(mi, mi.OFFSET + k, _UNSIGNED _BYTE)), 2);
NEXT
PRINT
_MEMPUT mi, mi.OFFSET + 3, &HFF AS _UNSIGNED _BYTE
_MEMPUT mi, mi.OFFSET + 4, &H99 AS _UNSIGNED _BYTE
_SOURCE img
PRINT HEX$(POINT(0, 0)); " "; HEX$(POINT(1, 0)); " "; HEX$(_MEMGET(mi, mi.OFFSET + 2, _UNSIGNED LONG))
_SOURCE _CONSOLE
_MEMFREE mi: _MEMFREE m
_FREEIMAGE img
SYSTEM
