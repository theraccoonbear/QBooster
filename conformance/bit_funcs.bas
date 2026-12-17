' Probes: _SETBIT, _RESETBIT, _TOGGLEBIT and _READBIT (libqb bitops.h: the value widened to _UNSIGNED _INTEGER64, a negative one sign-extended, the bit number a LONG) for each integer width, signed and unsigned, bits 0, 7, 15, 31 and 63, float arguments and the result types.
$CONSOLE:ONLY
DIM b AS _BYTE, ub AS _UNSIGNED _BYTE, i AS INTEGER, ui AS _UNSIGNED INTEGER, l AS LONG, ul AS _UNSIGNED LONG
DIM q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64, s AS SINGLE, d AS DOUBLE, n AS LONG
b = -128: ub = 128: i = -32768: ui = 32768: l = -2147483648: ul = 2147483648: q = -1: uq = 9223372036854775808
PRINT "set:"; _SETBIT(0, 0); _SETBIT(0, 7); _SETBIT(0, 15); _SETBIT(0, 31); _SETBIT(0, 63); _SETBIT(5, 0); _SETBIT(b, 0); _SETBIT(ub, 0)
PRINT "reset:"; _RESETBIT(255, 0); _RESETBIT(255, 7); _RESETBIT(b, 7); _RESETBIT(i, 15); _RESETBIT(l, 31); _RESETBIT(q, 63); _RESETBIT(uq, 63); _RESETBIT(ui, 15)
PRINT "toggle:"; _TOGGLEBIT(0, 3); _TOGGLEBIT(8, 3); _TOGGLEBIT(b, 63); _TOGGLEBIT(ub, 7); _TOGGLEBIT(ul, 31); _TOGGLEBIT(uq, 0)
PRINT "read:"; _READBIT(5, 0); _READBIT(5, 1); _READBIT(b, 7); _READBIT(b, 63); _READBIT(ub, 7); _READBIT(ub, 8); _READBIT(i, 15); _READBIT(i, 40); _READBIT(ui, 15); _READBIT(ui, 63)
PRINT "read2:"; _READBIT(l, 31); _READBIT(l, 32); _READBIT(ul, 31); _READBIT(ul, 32); _READBIT(q, 63); _READBIT(uq, 63); _READBIT(uq, 62)
s = 2.5: d = 3.5
PRINT "floats:"; _SETBIT(s, 0); _SETBIT(d, 0); _READBIT(6, s); _READBIT(6, d); _TOGGLEBIT(-1.5, 0); _RESETBIT(7, 0.5)
PRINT "types:"; _SETBIT(0, 63) + _SETBIT(0, 63); _READBIT(1, 0) * 3; _RESETBIT(-1, 0) > 0; HEX$(_SETBIT(b, 0)); "|"; HEX$(_READBIT(1, 0))
n = 4
PRINT "var bit:"; _SETBIT(0, n); _RESETBIT(31, n); _TOGGLEBIT(16, n); _READBIT(16, n)
PRINT "STR$:"; STR$(_SETBIT(0, 63)); STR$(_READBIT(0, 0)); STR$(_READBIT(1, 0))
SYSTEM
