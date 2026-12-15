' CINT, CLNG, INT, FIX and the rounding of assignments to integers
$CONSOLE:ONLY
DIM i AS INTEGER, l AS LONG, q AS _INTEGER64, d AS DOUBLE, a AS SINGLE
PRINT CINT(2.5); CINT(-2.5); CINT(3.5); CINT(-3.5); CINT(0.5); CINT(1.5); CINT(2.4999)
PRINT CLNG(2.5); CLNG(-2.5); CLNG(3.5); CLNG(100000.5)
PRINT INT(2.5); INT(-2.5); INT(2.9); INT(-0.1); INT(7)
PRINT FIX(2.5); FIX(-2.5); FIX(2.9); FIX(-2.9); FIX(7)
i = 2.5: PRINT i;
i = 3.5: PRINT i;
i = -2.5: PRINT i;
i = 2.6: PRINT i
l = 2.5: PRINT l;
l = -2.5: PRINT l;
l = 3.5: PRINT l
q = 2.5: PRINT q;
q = 1D+15 + 0.5: PRINT q
d = 2.5000001#: i = d: l = d: PRINT i; l
d = 32767.4: i = d: PRINT i
a = 7.9: i = a: l = a * 2: PRINT i; l
SYSTEM
