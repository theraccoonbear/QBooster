' (_OFFSET is 8 bytes on 64-bit hosts, the only ones qbooster supports) _MEM(variable) and _MEM(array): SIZE, TYPE, ELEMENTSIZE, IMAGE and SOUND for every scalar type, fixed strings, arrays and array elements
$CONSOLE:ONLY
DIM m AS _MEM
DIM by AS _BYTE, ub AS _UNSIGNED _BYTE, i AS INTEGER, ui AS _UNSIGNED INTEGER
DIM l AS LONG, ul AS _UNSIGNED LONG, q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64
DIM s AS SINGLE, d AS DOUBLE, f5 AS STRING * 5, o AS _OFFSET, uo AS _UNSIGNED _OFFSET
DIM a(1 TO 4) AS INTEGER, b(2, 3) AS DOUBLE, c(3) AS STRING * 3, e(-1 TO 1, 5) AS _BYTE
REDIM r(10) AS LONG
REDIM g(1 TO 3) AS _UNSIGNED _BYTE
REDIM u(4) AS LONG
DIM n AS LONG

m = _MEM(by): Show "byte", m
m = _MEM(ub): Show "ubyte", m
m = _MEM(i): Show "integer", m
m = _MEM(ui): Show "uinteger", m
m = _MEM(l): Show "long", m
m = _MEM(ul): Show "ulong", m
m = _MEM(q): Show "int64", m
m = _MEM(uq): Show "uint64", m
m = _MEM(s): Show "single", m
m = _MEM(d): Show "double", m
m = _MEM(f5): Show "fixed", m
m = _MEM(o): Show "offset", m
m = _MEM(uo): Show "uoffset", m
m = _MEM(a()): Show "a()", m
m = _MEM(b()): Show "b()", m
m = _MEM(c()): Show "c()", m
m = _MEM(e()): Show "e()", m
m = _MEM(r()): Show "r()", m
REDIM r(2 TO 7) AS LONG
m = _MEM(r()): Show "r() 2", m
m = _MEM(a(2)): Show "a(2)", m
m = _MEM(b(1, 1)): Show "b(1,1)", m
m = _MEM(c(2)): Show "c(2)", m
m = _MEM(r(3)): Show "r(3)", m
m = _MEM(a(1)): Show "a(1)", m
ERASE g
m = _MEM(g()): Show "erased g()", m
ERASE u
m = _MEM(u()): Show "erased u()", m
m = _MEMNEW(24)
Show "new", m
_MEMFREE m
m = _MEMNEW(0)
Show "new0", m
n = 5
m = _MEM(n)
n = 5
PRINT "copy"; m.SIZE
SYSTEM

SUB Show (label AS STRING, k AS _MEM)
    PRINT label; k.SIZE; k.TYPE; k.ELEMENTSIZE; k.IMAGE; k.SOUND
END SUB
