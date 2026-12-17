' SWAP between a signed and an unsigned type of one width exchanges the bits (qb64pe swap_8/16/32/64)
$CONSOLE:ONLY
DIM b AS _BYTE, ub AS _UNSIGNED _BYTE
b = -1: ub = 128: SWAP b, ub: PRINT b; ub
DIM i AS INTEGER, ui AS _UNSIGNED INTEGER
i = -2: ui = 40000: SWAP i, ui: PRINT i; ui
SWAP ui, i: PRINT i; ui
DIM l AS LONG, ul AS _UNSIGNED LONG
l = -3: ul = 3000000000: SWAP l, ul: PRINT l; ul
DIM q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64
q = -4: uq = 10000000000000000000: SWAP q, uq: PRINT q; uq
DIM o AS _OFFSET, uo AS _UNSIGNED _OFFSET
o = -5: uo = 6: SWAP o, uo: PRINT o; uo
DIM a(2) AS INTEGER, ua(2) AS _UNSIGNED INTEGER
a(1) = -6: ua(2) = 65000: SWAP a(1), ua(2): PRINT a(1); ua(2)
SYSTEM
