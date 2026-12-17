' Probes: _CLAMP(value, limit1, limit2) (libqb func_clamp): limits in either order, value below, inside and above, each numeric type, mixed types (the result type promotes all three), expressions and elements.
$CONSOLE:ONLY
DIM b AS _BYTE, ub AS _UNSIGNED _BYTE, i AS INTEGER, ui AS _UNSIGNED INTEGER, l AS LONG, ul AS _UNSIGNED LONG
DIM q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64, s AS SINGLE, d AS DOUBLE, f AS _FLOAT, o AS _OFFSET, uo AS _UNSIGNED _OFFSET
DIM a(2) AS LONG
b = -5: ub = 200: i = -300: ui = 60000: l = -70000: ul = 4000000000: q = -5000000000: uq = 18000000000000000000
s = 0.1: d = -0.2: f = 0.3: o = -7: uo = 9
a(0) = 1: a(1) = 2: a(2) = 3
PRINT "order:"; _CLAMP(5, 1, 10); _CLAMP(5, 10, 1); _CLAMP(0, 1, 10); _CLAMP(0, 10, 1); _CLAMP(11, 1, 10); _CLAMP(11, 10, 1); _CLAMP(3, 3, 3)
PRINT "edges:"; _CLAMP(1, 1, 10); _CLAMP(10, 1, 10); _CLAMP(10, 10, 1); _CLAMP(1, 10, 1)
PRINT "floats:"; _CLAMP(2.5, 1, 2); _CLAMP(0.5#, 1, 2); _CLAMP(s, d, f); _CLAMP(d, s, f); _CLAMP(f, d, s); _CLAMP(1 / 3, 0, 1)
PRINT "same:"; _CLAMP(b, b, b); _CLAMP(ub, ub, ub); _CLAMP(i, i, i); _CLAMP(ui, ui, ui); _CLAMP(l, l, l); _CLAMP(ul, ul, ul); _CLAMP(q, q, q); _CLAMP(uq, uq, uq); _CLAMP(s, s, s); _CLAMP(d, d, d); _CLAMP(f, f, f); _CLAMP(o, o, o); _CLAMP(uo, uo, uo)
PRINT "mixed1:"; _CLAMP(b, ub, i); _CLAMP(ub, b, 0); _CLAMP(i, ui, 0); _CLAMP(l, ul, 0); _CLAMP(q, uq, 0); _CLAMP(b, 0, ub); _CLAMP(ui, i, l)
PRINT "mixed2:"; _CLAMP(s, i, l); _CLAMP(l, s, 0); _CLAMP(q, s, d); _CLAMP(uq, 0, s); _CLAMP(d, q, uq); _CLAMP(f, b, ub); _CLAMP(i, f, 1)
PRINT "mixed3:"; _CLAMP(o, b, 0); _CLAMP(uo, o, 0); _CLAMP(o, uo, uq); _CLAMP(uo, q, 5); _CLAMP(o, s, 0); _CLAMP(uo, d, 1)
PRINT "elements:"; _CLAMP(a(0), a(1), a(2)); _CLAMP(a(2), a(0), a(1)); _CLAMP(a(1) * 10, a(0), a(2))
PRINT "nested:"; _CLAMP(_CLAMP(15, 0, 10), 5, 7); _CLAMP(_MIN(i, l), -100, 100)
PRINT "HEX$:"; HEX$(_CLAMP(-1, -2, 0)); "|"; HEX$(_CLAMP(-1%%, 0~%%, -2%%)); "|"; HEX$(_CLAMP(l, l, l))
i = _CLAMP(2.5, 0, 9): l = _CLAMP(-3.5, -9, 0)
PRINT "stores:"; i; l
SYSTEM
