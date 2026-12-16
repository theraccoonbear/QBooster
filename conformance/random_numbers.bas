' RANDOM files: PUT and GET of every numeric type by record number and in sequence, LOC, SEEK and LOF after each, records past the end and a partial record
$CONSOLE:ONLY
DIM b AS _BYTE, ub AS _UNSIGNED _BYTE, i AS INTEGER, ui AS _UNSIGNED INTEGER
DIM l AS LONG, ul AS _UNSIGNED LONG, q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64
DIM s AS SINGLE, d AS DOUBLE, o AS _OFFSET, uo AS _UNSIGNED _OFFSET
b = -2: ub = 200: i = -1234: ui = 65000: l = -123456789: ul = 4000000000
q = -1234567890123&&: uq = 18000000000000000000~&&: s = 1.5: d = -2.25: o = 77: uo = 99
OPEN "rn.dat" FOR RANDOM AS #1 LEN = 8
PRINT LOF(1); LOC(1); SEEK(1); EOF(1)
PUT #1, 1, b: PRINT LOF(1); LOC(1); SEEK(1)
PUT #1, 2, ub: PRINT LOF(1); LOC(1); SEEK(1)
PUT #1, 3, i: PRINT LOF(1); LOC(1); SEEK(1)
PUT #1, 4, ui: PRINT LOF(1); LOC(1); SEEK(1)
PUT #1, 5, l: PRINT LOF(1); LOC(1); SEEK(1)
PUT #1, 6, ul: PRINT LOF(1); LOC(1); SEEK(1)
PUT #1, 7, q: PRINT LOF(1); LOC(1); SEEK(1)
PUT #1, 8, uq: PRINT LOF(1); LOC(1); SEEK(1)
PUT #1, , s: PRINT LOF(1); LOC(1); SEEK(1)
PUT #1, , d: PRINT LOF(1); LOC(1); SEEK(1)
PUT 1, , o: PRINT LOF(1); LOC(1); SEEK(1)
PUT #1, 12, uo: PRINT LOF(1); LOC(1); SEEK(1); EOF(1)
CLOSE #1
dump "rn.dat"

DIM b2 AS _BYTE, ub2 AS _UNSIGNED _BYTE, i2 AS INTEGER, ui2 AS _UNSIGNED INTEGER
DIM l2 AS LONG, ul2 AS _UNSIGNED LONG, q2 AS _INTEGER64, uq2 AS _UNSIGNED _INTEGER64
DIM s2 AS SINGLE, d2 AS DOUBLE, o2 AS _OFFSET, uo2 AS _UNSIGNED _OFFSET
OPEN "rn.dat" FOR RANDOM AS #1 LEN = 8
GET #1, , b2: PRINT b2; LOC(1); SEEK(1)
GET #1, , ub2: PRINT ub2; LOC(1); SEEK(1)
GET #1, , i2: PRINT i2; LOC(1); SEEK(1)
GET #1, , ui2: PRINT ui2; LOC(1); SEEK(1)
GET 1, , l2: PRINT l2; LOC(1); SEEK(1)
GET #1, , ul2: PRINT ul2; LOC(1); SEEK(1)
GET #1, , q2: PRINT q2; LOC(1); SEEK(1)
GET #1, , uq2: PRINT uq2; LOC(1); SEEK(1)
GET #1, 12, uo2: PRINT uo2; LOC(1); SEEK(1); EOF(1)
GET #1, 9, s2: PRINT s2; LOC(1); SEEK(1)
GET #1, 10, d2: PRINT d2; LOC(1); SEEK(1)
GET #1, 11, o2: PRINT o2; LOC(1); SEEK(1); EOF(1)
' a LONG read from the middle of a record: the record number picks the record
GET #1, 5, i2: PRINT i2; LOC(1); SEEK(1)
' records past the end read as zeros and set EOF; the position moves by what was read
l2 = 5: GET #1, 13, l2: PRINT l2; LOC(1); SEEK(1); EOF(1); LOF(1)
d2 = 5: GET #1, 20, d2: PRINT d2; LOC(1); SEEK(1); EOF(1); LOF(1)
GET #1, 1, b2: PRINT b2; LOC(1); SEEK(1); EOF(1)
CLOSE #1

' a partial last record: the bytes there and zeros after them
_WRITEFILE "rn.dat", "ABCDEFGHIJK"
OPEN "rn.dat" FOR RANDOM AS #1 LEN = 8
q2 = 1: GET #1, 2, q2: PRINT HEX$(q2); LOC(1); SEEK(1); EOF(1)
l2 = 1: GET #1, 2, l2: PRINT HEX$(l2); LOC(1); SEEK(1); EOF(1)
q2 = 1: GET #1, , q2: PRINT HEX$(q2); LOC(1); SEEK(1); EOF(1)
' a short element moves the position to the next record; a PUT past the end leaves zeros between
PUT #1, 4, i: PRINT LOF(1); LOC(1); SEEK(1)
PUT #1, , i: PRINT LOF(1); LOC(1); SEEK(1)
CLOSE #1
dump "rn.dat"
KILL "rn.dat"
PRINT "end"
SYSTEM

SUB dump (f$)
    t$ = _READFILE$(f$)
    PRINT LEN(t$); ":";
    FOR k = 1 TO LEN(t$)
        PRINT " "; RIGHT$("0" + HEX$(ASC(MID$(t$, k, 1))), 2);
    NEXT
    PRINT
END SUB
