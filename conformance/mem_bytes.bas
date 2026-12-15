' _MEMGET of single bytes of multi-byte values. Assumes a little-endian host (every CI platform: x86-64 and arm64); qb64pe-blessed on x86-64
$CONSOLE:ONLY
DIM l AS LONG, q AS _INTEGER64, d AS DOUBLE, s AS SINGLE, i AS INTEGER, k AS LONG
DIM m AS _MEM
l = &H11223344
m = _MEM(l)
FOR k = 0 TO 3
    PRINT HEX$(_MEMGET(m, m.OFFSET + k, _UNSIGNED _BYTE));
NEXT
PRINT
q = &H0102030405060708
m = _MEM(q)
FOR k = 0 TO 7
    PRINT HEX$(_MEMGET(m, m.OFFSET + k, _UNSIGNED _BYTE));
NEXT
PRINT
i = -2
m = _MEM(i)
PRINT _MEMGET(m, m.OFFSET, _UNSIGNED _BYTE); _MEMGET(m, m.OFFSET + 1, _UNSIGNED _BYTE); _MEMGET(m, m.OFFSET + 1, _BYTE)
d = 1
m = _MEM(d)
FOR k = 0 TO 7
    PRINT HEX$(_MEMGET(m, m.OFFSET + k, _UNSIGNED _BYTE));
NEXT
PRINT
s = -2
m = _MEM(s)
FOR k = 0 TO 3
    PRINT HEX$(_MEMGET(m, m.OFFSET + k, _UNSIGNED _BYTE));
NEXT
PRINT
_MEMPUT m, m.OFFSET + 3, &H3F AS _UNSIGNED _BYTE
_MEMPUT m, m.OFFSET + 2, &H80 AS _UNSIGNED _BYTE
PRINT s
SYSTEM
