' Probes: _ROL and _ROR (libqb func__rol/func__ror<T>: T the unsigned type of the value's width, the count modulo the width) for each integer width, signed and unsigned values, counts 0, 1, at and beyond the width and negative, and the unsigned result types.
$CONSOLE:ONLY
DIM b AS _BYTE, ub AS _UNSIGNED _BYTE, i AS INTEGER, ui AS _UNSIGNED INTEGER, l AS LONG, ul AS _UNSIGNED LONG
DIM q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64, o AS _OFFSET, uo AS _UNSIGNED _OFFSET, n AS LONG
b = -127: ub = 129: i = -32767: ui = 32769: l = -2147483647: ul = 2147483649: q = -9223372036854775807: uq = 9223372036854775809
o = -2: uo = 3
PRINT "rol 8:"; _ROL(b, 0); _ROL(b, 1); _ROL(ub, 1); _ROL(ub, 7); _ROL(ub, 8); _ROL(ub, 9); _ROL(ub, -1); _ROL(ub, 100)
PRINT "ror 8:"; _ROR(b, 1); _ROR(ub, 1); _ROR(ub, 8); _ROR(ub, 9); _ROR(ub, -1)
PRINT "rol 16:"; _ROL(i, 1); _ROL(ui, 1); _ROL(ui, 15); _ROL(ui, 16); _ROL(ui, 17); _ROL(ui, -1)
PRINT "ror 16:"; _ROR(i, 1); _ROR(ui, 1); _ROR(ui, 16); _ROR(ui, 17); _ROR(ui, -3)
PRINT "rol 32:"; _ROL(l, 1); _ROL(ul, 1); _ROL(ul, 31); _ROL(ul, 32); _ROL(ul, 33); _ROL(ul, -1)
PRINT "ror 32:"; _ROR(l, 1); _ROR(ul, 1); _ROR(ul, 32); _ROR(ul, 33); _ROR(ul, -1)
PRINT "rol 64:"; _ROL(q, 1); _ROL(uq, 1); _ROL(uq, 63); _ROL(uq, 64); _ROL(uq, 65); _ROL(uq, -1); _ROL(o, 1); _ROL(uo, 63)
PRINT "ror 64:"; _ROR(q, 1); _ROR(uq, 1); _ROR(uq, 64); _ROR(uq, 65); _ROR(uq, -1); _ROR(o, 1); _ROR(uo, 1)
PRINT "literals:"; _ROL(1, 1); _ROL(&H8000, 1); _ROR(1, 1); _ROL(1&, 31); _ROR(1&&, 1); _ROL(-1, 3); _ROL(70000, 4)
n = 3
PRINT "var count:"; _ROL(ub, n); _ROR(ui, n); _ROL(1~&, n); _ROR(8~&&, n)
PRINT "types:"; _ROL(b, 1) + 1; _ROR(ub, 1) * 2; HEX$(_ROL(b, 0)); "|"; HEX$(_ROR(i, 0)); "|"; HEX$(_ROL(l, 0)); "|"; HEX$(_ROL(q, 0))
PRINT "nested:"; _ROR(_ROL(ub, 3), 3); _ROL(_ROL(ui, 8), 8)
SYSTEM
