' SIN/COS/TAN/ATN/SQR/ABS/SGN, _PI, _ATAN2, _ASIN: values and result types for INTEGER, LONG, _INTEGER64, SINGLE, DOUBLE arguments (ATN(2) and _ASIN(0.5): math_libm)
$CONSOLE:ONLY
ON ERROR GOTO bad
DIM i AS INTEGER, l AS LONG, q AS _INTEGER64, s AS SINGLE, d AS DOUBLE
i = 2: l = 2: q = 2: s = 2: d = 2
DIM i1 AS INTEGER, l1 AS LONG, s1 AS SINGLE, d1 AS DOUBLE
i1 = 1: l1 = 1: s1 = 1: d1 = 1
PRINT SIN(i); SIN(l); SIN(q); SIN(s); SIN(d); SIN(2); SIN(2.0); SIN(2#)
PRINT COS(i); COS(l); COS(s); COS(d)
PRINT TAN(i); TAN(l); TAN(s); TAN(d)
PRINT ATN(i1); ATN(l1); ATN(s1); ATN(d1)
PRINT SQR(i); SQR(l); SQR(q); SQR(s); SQR(d); SQR(0); SQR(1E+10)
PRINT SQR(-1)
PRINT ABS(-i); ABS(-l); ABS(-q); ABS(-s); ABS(-d); ABS(-2.5); ABS(3); ABS(-32768)
PRINT SGN(-i); SGN(0); SGN(l); SGN(-s); SGN(d); SGN(-0.0001); SGN(q)
PRINT _PI; _PI(2); _PI(i); _PI(0.5!)
PRINT _ATAN2(1, 1); _ATAN2(s, d); _ATAN2(s, s); _ATAN2(-1, 0); _ATAN2(0, -1); _ATAN2(0, 0)
PRINT _ASIN(-1); _ASIN(s / 4); _ASIN(1); _ASIN(-d / 2)
PRINT _ASIN(2)
PRINT SIN(s) * 2; SQR(s) + 1; ABS(s) / 3; _PI * s
x = SIN(1): PRINT x
y# = SIN(1): PRINT y#
y# = SIN(1#): PRINT y#
PRINT INT(-2.5); FIX(-2.5); CINT(-2.5); CLNG(-3.5); INT(s / 3); FIX(d / 3)
PRINT "end"
SYSTEM
bad:
PRINT "error"; ERR
RESUME NEXT
