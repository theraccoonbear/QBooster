' Probes: _ROUND (libqb func_round_double/func_round_float: qbr, ties to even; an integer argument is passed as it is and typed _INTEGER64, an _OFFSET one keeps its type) and _CEIL (QB type _FLOAT; std::ceil of the argument as it is, an integer in double) for each numeric type, halves, negatives and the result type.
$CONSOLE:ONLY
DIM b AS _BYTE, ub AS _UNSIGNED _BYTE, i AS INTEGER, ui AS _UNSIGNED INTEGER, l AS LONG, ul AS _UNSIGNED LONG
DIM q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64, s AS SINGLE, d AS DOUBLE, f AS _FLOAT, o AS _OFFSET, uo AS _UNSIGNED _OFFSET
b = -5: ub = 200: i = -300: ui = 60000: l = -70000: ul = 4000000000: q = -5000000000: uq = 18446744073709551615
o = -7: uo = 9
PRINT "round halves:"; _ROUND(0.5); _ROUND(1.5); _ROUND(2.5); _ROUND(-0.5); _ROUND(-1.5); _ROUND(-2.5); _ROUND(2.5#); _ROUND(3.5#)
PRINT "round:"; _ROUND(1.4); _ROUND(1.6); _ROUND(-1.4); _ROUND(-1.6); _ROUND(123456.7#); _ROUND(-0.4)
s = 2.5: d = 3.5: f = -4.5
PRINT "round vars:"; _ROUND(s); _ROUND(d); _ROUND(f); _ROUND(b); _ROUND(ub); _ROUND(i); _ROUND(ui); _ROUND(l); _ROUND(ul); _ROUND(q); _ROUND(uq); _ROUND(o); _ROUND(uo)
PRINT "round exprs:"; _ROUND(7 / 2); _ROUND(s * 3); _ROUND(1E+15 + 0.5#); _ROUND(i + 1)
PRINT "round type:"; _ROUND(2.5) / 2; HEX$(_ROUND(-1.0)); "|"; HEX$(_ROUND(b)); "|"; HEX$(_ROUND(uo)); "|"; STR$(_ROUND(uq))
s = 1.25: d = -1.25: f = 2.0
PRINT "ceil:"; _CEIL(1.25); _CEIL(-1.25); _CEIL(2); _CEIL(-0.5); _CEIL(0); _CEIL(s); _CEIL(d); _CEIL(f); _CEIL(9.000001#)
PRINT "ceil ints:"; _CEIL(b); _CEIL(ub); _CEIL(i); _CEIL(ui); _CEIL(l); _CEIL(ul); _CEIL(o); _CEIL(uo)
PRINT "ceil type:"; _CEIL(1.25) / 3; _CEIL(s) * 1.1; STR$(_CEIL(0.1))
i = _CEIL(2.1): l = _ROUND(-2.5)
PRINT "stores:"; i; l
SYSTEM
