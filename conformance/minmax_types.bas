' Probes: _MIN and _MAX of every pair of numeric variable types; the values show the result type (qb64pe Type_PromoteArithmeticType: the larger type, a float over an integer, an unsigned type over a signed one of its size).
$CONSOLE:ONLY
DIM b AS _BYTE, ub AS _UNSIGNED _BYTE, i AS INTEGER, ui AS _UNSIGNED INTEGER, l AS LONG, ul AS _UNSIGNED LONG
DIM q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64, s AS SINGLE, d AS DOUBLE, f AS _FLOAT, o AS _OFFSET, uo AS _UNSIGNED _OFFSET
b = -5: ub = 200: i = -300: ui = 60000: l = -70000: ul = 4000000000: q = -5000000000: uq = 18000000000000000000
s = 0.1: d = -0.2: f = 0.3: o = -7: uo = 9
PRINT "min b:"; _MIN(b, b); _MIN(b, ub); _MIN(b, i); _MIN(b, ui); _MIN(b, l); _MIN(b, ul); _MIN(b, q); _MIN(b, uq); _MIN(b, s); _MIN(b, d); _MIN(b, f); _MIN(b, o); _MIN(b, uo)
PRINT "min ub:"; _MIN(ub, b); _MIN(ub, ub); _MIN(ub, i); _MIN(ub, ui); _MIN(ub, l); _MIN(ub, ul); _MIN(ub, q); _MIN(ub, uq); _MIN(ub, s); _MIN(ub, d); _MIN(ub, f); _MIN(ub, o); _MIN(ub, uo)
PRINT "min i:"; _MIN(i, b); _MIN(i, ub); _MIN(i, i); _MIN(i, ui); _MIN(i, l); _MIN(i, ul); _MIN(i, q); _MIN(i, uq); _MIN(i, s); _MIN(i, d); _MIN(i, f); _MIN(i, o); _MIN(i, uo)
PRINT "min ui:"; _MIN(ui, b); _MIN(ui, ub); _MIN(ui, i); _MIN(ui, ui); _MIN(ui, l); _MIN(ui, ul); _MIN(ui, q); _MIN(ui, uq); _MIN(ui, s); _MIN(ui, d); _MIN(ui, f); _MIN(ui, o); _MIN(ui, uo)
PRINT "min l:"; _MIN(l, b); _MIN(l, ub); _MIN(l, i); _MIN(l, ui); _MIN(l, l); _MIN(l, ul); _MIN(l, q); _MIN(l, uq); _MIN(l, s); _MIN(l, d); _MIN(l, f); _MIN(l, o); _MIN(l, uo)
PRINT "min ul:"; _MIN(ul, b); _MIN(ul, ub); _MIN(ul, i); _MIN(ul, ui); _MIN(ul, l); _MIN(ul, ul); _MIN(ul, q); _MIN(ul, uq); _MIN(ul, s); _MIN(ul, d); _MIN(ul, f); _MIN(ul, o); _MIN(ul, uo)
PRINT "min q:"; _MIN(q, b); _MIN(q, ub); _MIN(q, i); _MIN(q, ui); _MIN(q, l); _MIN(q, ul); _MIN(q, q); _MIN(q, uq); _MIN(q, s); _MIN(q, d); _MIN(q, f); _MIN(q, o); _MIN(q, uo)
PRINT "min uq:"; _MIN(uq, b); _MIN(uq, ub); _MIN(uq, i); _MIN(uq, ui); _MIN(uq, l); _MIN(uq, ul); _MIN(uq, q); _MIN(uq, uq); _MIN(uq, s); _MIN(uq, d); _MIN(uq, f); _MIN(uq, o); _MIN(uq, uo)
PRINT "min s:"; _MIN(s, b); _MIN(s, ub); _MIN(s, i); _MIN(s, ui); _MIN(s, l); _MIN(s, ul); _MIN(s, q); _MIN(s, uq); _MIN(s, s); _MIN(s, d); _MIN(s, f); _MIN(s, o); _MIN(s, uo)
PRINT "min d:"; _MIN(d, b); _MIN(d, ub); _MIN(d, i); _MIN(d, ui); _MIN(d, l); _MIN(d, ul); _MIN(d, q); _MIN(d, uq); _MIN(d, s); _MIN(d, d); _MIN(d, f); _MIN(d, o); _MIN(d, uo)
PRINT "min f:"; _MIN(f, b); _MIN(f, ub); _MIN(f, i); _MIN(f, ui); _MIN(f, l); _MIN(f, ul); _MIN(f, q); _MIN(f, uq); _MIN(f, s); _MIN(f, d); _MIN(f, f); _MIN(f, o); _MIN(f, uo)
PRINT "min o:"; _MIN(o, b); _MIN(o, ub); _MIN(o, i); _MIN(o, ui); _MIN(o, l); _MIN(o, ul); _MIN(o, q); _MIN(o, uq); _MIN(o, s); _MIN(o, d); _MIN(o, f); _MIN(o, o); _MIN(o, uo)
PRINT "min uo:"; _MIN(uo, b); _MIN(uo, ub); _MIN(uo, i); _MIN(uo, ui); _MIN(uo, l); _MIN(uo, ul); _MIN(uo, q); _MIN(uo, uq); _MIN(uo, s); _MIN(uo, d); _MIN(uo, f); _MIN(uo, o); _MIN(uo, uo)
PRINT "max b:"; _MAX(b, b); _MAX(b, ub); _MAX(b, i); _MAX(b, ui); _MAX(b, l); _MAX(b, ul); _MAX(b, q); _MAX(b, uq); _MAX(b, s); _MAX(b, d); _MAX(b, f); _MAX(b, o); _MAX(b, uo)
PRINT "max ub:"; _MAX(ub, b); _MAX(ub, ub); _MAX(ub, i); _MAX(ub, ui); _MAX(ub, l); _MAX(ub, ul); _MAX(ub, q); _MAX(ub, uq); _MAX(ub, s); _MAX(ub, d); _MAX(ub, f); _MAX(ub, o); _MAX(ub, uo)
PRINT "max i:"; _MAX(i, b); _MAX(i, ub); _MAX(i, i); _MAX(i, ui); _MAX(i, l); _MAX(i, ul); _MAX(i, q); _MAX(i, uq); _MAX(i, s); _MAX(i, d); _MAX(i, f); _MAX(i, o); _MAX(i, uo)
PRINT "max ui:"; _MAX(ui, b); _MAX(ui, ub); _MAX(ui, i); _MAX(ui, ui); _MAX(ui, l); _MAX(ui, ul); _MAX(ui, q); _MAX(ui, uq); _MAX(ui, s); _MAX(ui, d); _MAX(ui, f); _MAX(ui, o); _MAX(ui, uo)
PRINT "max l:"; _MAX(l, b); _MAX(l, ub); _MAX(l, i); _MAX(l, ui); _MAX(l, l); _MAX(l, ul); _MAX(l, q); _MAX(l, uq); _MAX(l, s); _MAX(l, d); _MAX(l, f); _MAX(l, o); _MAX(l, uo)
PRINT "max ul:"; _MAX(ul, b); _MAX(ul, ub); _MAX(ul, i); _MAX(ul, ui); _MAX(ul, l); _MAX(ul, ul); _MAX(ul, q); _MAX(ul, uq); _MAX(ul, s); _MAX(ul, d); _MAX(ul, f); _MAX(ul, o); _MAX(ul, uo)
PRINT "max q:"; _MAX(q, b); _MAX(q, ub); _MAX(q, i); _MAX(q, ui); _MAX(q, l); _MAX(q, ul); _MAX(q, q); _MAX(q, uq); _MAX(q, s); _MAX(q, d); _MAX(q, f); _MAX(q, o); _MAX(q, uo)
PRINT "max uq:"; _MAX(uq, b); _MAX(uq, ub); _MAX(uq, i); _MAX(uq, ui); _MAX(uq, l); _MAX(uq, ul); _MAX(uq, q); _MAX(uq, uq); _MAX(uq, s); _MAX(uq, d); _MAX(uq, f); _MAX(uq, o); _MAX(uq, uo)
PRINT "max s:"; _MAX(s, b); _MAX(s, ub); _MAX(s, i); _MAX(s, ui); _MAX(s, l); _MAX(s, ul); _MAX(s, q); _MAX(s, uq); _MAX(s, s); _MAX(s, d); _MAX(s, f); _MAX(s, o); _MAX(s, uo)
PRINT "max d:"; _MAX(d, b); _MAX(d, ub); _MAX(d, i); _MAX(d, ui); _MAX(d, l); _MAX(d, ul); _MAX(d, q); _MAX(d, uq); _MAX(d, s); _MAX(d, d); _MAX(d, f); _MAX(d, o); _MAX(d, uo)
PRINT "max f:"; _MAX(f, b); _MAX(f, ub); _MAX(f, i); _MAX(f, ui); _MAX(f, l); _MAX(f, ul); _MAX(f, q); _MAX(f, uq); _MAX(f, s); _MAX(f, d); _MAX(f, f); _MAX(f, o); _MAX(f, uo)
PRINT "max o:"; _MAX(o, b); _MAX(o, ub); _MAX(o, i); _MAX(o, ui); _MAX(o, l); _MAX(o, ul); _MAX(o, q); _MAX(o, uq); _MAX(o, s); _MAX(o, d); _MAX(o, f); _MAX(o, o); _MAX(o, uo)
PRINT "max uo:"; _MAX(uo, b); _MAX(uo, ub); _MAX(uo, i); _MAX(uo, ui); _MAX(uo, l); _MAX(uo, ul); _MAX(uo, q); _MAX(uo, uq); _MAX(uo, s); _MAX(uo, d); _MAX(uo, f); _MAX(uo, o); _MAX(uo, uo)
SYSTEM
