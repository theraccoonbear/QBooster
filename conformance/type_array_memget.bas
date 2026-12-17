' Probes _MEMGET and _MEMPUT into and out of a whole array element of a TYPE, and _MEMFILL without AS from one, from a variable and from an array element
$CONSOLE:ONLY
TYPE Grid
    head AS LONG
    g(0 TO 2, 0 TO 1) AS INTEGER
    tail AS LONG
END TYPE
TYPE Dbl
    d(1 TO 4) AS DOUBLE
END TYPE
DIM a AS Grid, b(1) AS Grid
DIM da AS Dbl
DIM m AS _MEM, md AS _MEM
DIM i AS LONG, j AS LONG
DIM pat AS LONG, arr(2) AS _BYTE
FOR i = 0 TO 2: FOR j = 0 TO 1: a.g(i, j) = i * 10 + j + 1: NEXT: NEXT
b(1).head = 5: b(1).tail = 6
m = _MEM(a.g)
_MEMGET m, m.OFFSET, b(1).g
PRINT b(1).g(0, 0); b(1).g(2, 1); b(1).g(1, 0); b(1).head; b(1).tail
b(1).g(0, 0) = 700: b(1).g(2, 1) = 701
_MEMPUT m, m.OFFSET, b(1).g
PRINT a.g(0, 0); a.g(2, 1); a.g(1, 1)
_MEMFILL m, m.OFFSET, m.SIZE, 0 AS INTEGER
PRINT a.g(0, 0); a.g(2, 1)
FOR i = 0 TO 2: FOR j = 0 TO 1: b(1).g(i, j) = 50 + i * 10 + j: NEXT: NEXT
_MEMFILL m, m.OFFSET, m.SIZE, b(1).g
PRINT a.g(0, 0); a.g(1, 0); a.g(2, 1); a.head; a.tail
_MEMFILL m, m.OFFSET + 2, 4, b(1).g
PRINT a.g(0, 0); a.g(1, 0); a.g(2, 0)
pat = &H00090008
_MEMFILL m, m.OFFSET, m.SIZE, pat
PRINT a.g(0, 0); a.g(1, 0); a.g(2, 1)
arr(1) = 3
_MEMFILL m, m.OFFSET, m.SIZE, arr(1)
PRINT a.g(0, 0); a.g(2, 1)
_MEMFILL m, m.OFFSET, 4, b(1).g(2, 1)
PRINT a.g(0, 0); a.g(1, 0); a.g(2, 0)
FOR i = 1 TO 4: da.d(i) = i / 4: NEXT
md = _MEM(da.d)
_MEMGET md, md.OFFSET + 8, pat
PRINT HEX$(pat)
_MEMFREE m: _MEMFREE md
SYSTEM
