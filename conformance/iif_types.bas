' _IIF: the result type of every pair of numeric types (Type_PromoteArithmeticType), seen through the value and an overflowing product
$CONSOLE:ONLY
DIM b AS _BYTE, ub AS _UNSIGNED _BYTE, i AS INTEGER, ui AS _UNSIGNED INTEGER
DIM l AS LONG, ul AS _UNSIGNED LONG, q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64
DIM s AS SINGLE, d AS DOUBLE, f AS _FLOAT, o AS _OFFSET
b = 100: ub = 200: i = 20000: ui = 60000
l = 2000000000: ul = 4000000000~&: q = 5000000000: uq = 18000000000000000000~&&
s = 1.5: d = 2.25: f = 3.125: o = 7
PRINT "b:b"; _IIF(-1, b, b) * 1000; _IIF(0, b, b)
PRINT "b:ub"; _IIF(-1, b, ub) * 1000; _IIF(0, b, ub) * 1000
PRINT "b:i"; _IIF(-1, b, i) * 1000; _IIF(0, b, i) * 1000
PRINT "b:ui"; _IIF(-1, b, ui) * 100000; _IIF(0, b, ui) * 100000
PRINT "b:l"; _IIF(-1, b, l) * 100; _IIF(0, b, l) * 100
PRINT "b:ul"; _IIF(-1, b, ul) * 2; _IIF(0, b, ul) * 2
PRINT "b:q"; _IIF(-1, b, q) * 1000000000000; _IIF(0, b, q) * 100
PRINT "b:uq"; _IIF(-1, b, uq) * 2; _IIF(0, b, uq) * 2
PRINT "b:s"; _IIF(-1, b, s) / 3; _IIF(0, b, s) / 3
PRINT "b:d"; _IIF(-1, b, d) / 3; _IIF(0, b, d) / 3
PRINT "b:f"; _IIF(-1, b, f) / 3; _IIF(0, b, f) / 3
PRINT "ub:ub"; _IIF(-1, ub, ub) * 1000; _IIF(0, ub, ub) * 1000
PRINT "ub:i"; _IIF(-1, ub, i) * 1000; _IIF(0, ub, i) * 1000
PRINT "ub:ui"; _IIF(-1, ub, ui) * 100000; _IIF(0, ub, ui) * 100000
PRINT "ub:l"; _IIF(-1, ub, l) * 100; _IIF(0, ub, l) * 100
PRINT "ub:ul"; _IIF(-1, ub, ul) * 2; _IIF(0, ub, ul) * 2
PRINT "ub:q"; _IIF(-1, ub, q) * 100; _IIF(0, ub, q) * 100
PRINT "ub:uq"; _IIF(-1, ub, uq) * 2; _IIF(0, ub, uq) * 2
PRINT "ub:s"; _IIF(-1, ub, s) / 3; _IIF(0, ub, s) / 3
PRINT "i:i"; _IIF(-1, i, i) * 100000; _IIF(0, i, i) * 100000
PRINT "i:ui"; _IIF(-1, i, ui) * 100000; _IIF(0, i, ui) * 100000
PRINT "i:l"; _IIF(-1, i, l) * 100000; _IIF(0, i, l) * 100000
PRINT "i:ul"; _IIF(-1, i, ul) * 2; _IIF(0, i, ul) * 2
PRINT "i:q"; _IIF(-1, i, q) * 100000; _IIF(0, i, q) * 100000
PRINT "i:uq"; _IIF(-1, i, uq) * 2; _IIF(0, i, uq) * 2
PRINT "i:s"; _IIF(-1, i, s) / 3; _IIF(0, i, s) / 3
PRINT "i:d"; _IIF(-1, i, d) / 3; _IIF(0, i, d) / 3
PRINT "ui:ui"; _IIF(-1, ui, ui) * 100000; _IIF(0, ui, ui) * 100000
PRINT "ui:l"; _IIF(-1, ui, l) * 100000; _IIF(0, ui, l) * 100000
PRINT "ui:ul"; _IIF(-1, ui, ul) * 2; _IIF(0, ui, ul) * 2
PRINT "ui:q"; _IIF(-1, ui, q) * 100000; _IIF(0, ui, q) * 100000
PRINT "ui:uq"; _IIF(-1, ui, uq) * 2; _IIF(0, ui, uq) * 2
PRINT "ui:s"; _IIF(-1, ui, s) / 3; _IIF(0, ui, s) / 3
PRINT "l:l"; _IIF(-1, l, l) * 3; _IIF(0, l, l) * 3
PRINT "l:ul"; _IIF(-1, l, ul) * 2; _IIF(0, l, ul) * 2
PRINT "l:q"; _IIF(-1, l, q) * 3; _IIF(0, l, q) * 3
PRINT "l:uq"; _IIF(-1, l, uq) * 2; _IIF(0, l, uq) * 2
PRINT "l:s"; _IIF(-1, l, s) / 3; _IIF(0, l, s) / 3
PRINT "l:d"; _IIF(-1, l, d) / 3; _IIF(0, l, d) / 3
PRINT "l:f"; _IIF(-1, l, f) / 3; _IIF(0, l, f) / 3
PRINT "ul:ul"; _IIF(-1, ul, ul) * 2; _IIF(0, ul, ul) * 2
PRINT "ul:q"; _IIF(-1, ul, q) * 3; _IIF(0, ul, q) * 3
PRINT "ul:uq"; _IIF(-1, ul, uq) * 2; _IIF(0, ul, uq) * 2
PRINT "ul:s"; _IIF(-1, ul, s) / 3; _IIF(0, ul, s) / 3
PRINT "ul:d"; _IIF(-1, ul, d) / 3; _IIF(0, ul, d) / 3
PRINT "q:q"; _IIF(-1, q, q) * 3; _IIF(0, q, q) * 3
PRINT "q:uq"; _IIF(-1, q, uq) * 2; _IIF(0, q, uq) * 2
PRINT "q:s"; _IIF(-1, q, s) / 3; _IIF(0, q, s) / 3
PRINT "q:d"; _IIF(-1, q, d) / 3; _IIF(0, q, d) / 3
PRINT "q:f"; _IIF(-1, q, f) / 3; _IIF(0, q, f) / 3
PRINT "uq:uq"; _IIF(-1, uq, uq) * 2; _IIF(0, uq, uq) * 2
PRINT "uq:s"; _IIF(-1, uq, s) / 3; _IIF(0, uq, s) / 3
PRINT "uq:d"; _IIF(-1, uq, d) / 3; _IIF(0, uq, d) / 3
PRINT "uq:f"; _IIF(-1, uq, f) / 3; _IIF(0, uq, f) / 3
PRINT "s:s"; _IIF(-1, s, s) / 3; _IIF(0, s, s) / 3
PRINT "s:d"; _IIF(-1, s, d) / 3; _IIF(0, s, d) / 3
PRINT "s:f"; _IIF(-1, s, f) / 3; _IIF(0, s, f) / 3
PRINT "d:d"; _IIF(-1, d, d) / 3; _IIF(0, d, d) / 3
PRINT "d:f"; _IIF(-1, d, f) / 3; _IIF(0, d, f) / 3
PRINT "f:f"; _IIF(-1, f, f) / 3; _IIF(0, f, f) / 3
PRINT "f:s"; _IIF(-1, f, s) / 3; _IIF(0, f, s) / 3
PRINT "d:s"; _IIF(-1, d, s) / 3; _IIF(0, d, s) / 3
PRINT "s:l"; _IIF(-1, s, l) / 3; _IIF(0, s, l) / 3
PRINT "s:b"; _IIF(-1, s, b) / 3; _IIF(0, s, b) / 3
PRINT "l:b"; _IIF(-1, l, b) * 3; _IIF(0, l, b) * 3
PRINT "l:i"; _IIF(-1, l, i) * 3; _IIF(0, l, i) * 3
PRINT "uq:l"; _IIF(-1, uq, l) * 2; _IIF(0, uq, l) * 2
PRINT "uq:b"; _IIF(-1, uq, b) * 2; _IIF(0, uq, b) * 2
PRINT "q:ul"; _IIF(-1, q, ul) * 3; _IIF(0, q, ul) * 3
PRINT "o:o"; _IIF(-1, o, o); _IIF(0, o, o)
PRINT "o:l"; _IIF(-1, o, l); _IIF(0, o, l)
PRINT "l:o"; _IIF(-1, l, o); _IIF(0, l, o)
PRINT "o:d"; _IIF(-1, o, d); _IIF(0, o, d)
PRINT "lit"; _IIF(-1, 1, 2); _IIF(-1, 1.5, 2); _IIF(-1, 1, 2.5#); _IIF(0, 1, 2.5!); _IIF(0, 1, 2.5##)
PRINT "lit"; _IIF(-1, 3000000000, 2); _IIF(0, 1, 30000000000); _IIF(0, &HFFFFFFFF, 2)
PRINT "cond f"; _IIF(0.5, 1, 2); _IIF(-0.5, 1, 2); _IIF(0.0, 1, 2); _IIF(f, 1, 2); _IIF(uq, 1, 2); _IIF(o, 1, 2)
PRINT "cond i"; _IIF(b, 1, 2); _IIF(0, 1, 2); _IIF(256, 1, 2); _IIF(&H80000000, 1, 2)
SYSTEM
