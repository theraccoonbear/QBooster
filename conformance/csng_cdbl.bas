' Probes: CSNG and CDBL of INTEGER, LONG, _INTEGER64, unsigned, SINGLE, DOUBLE and _FLOAT arguments (result types and precision) and error 6 for out-of-range values.
$CONSOLE:ONLY
ON ERROR GOTO bad
DIM i AS INTEGER, l AS LONG, q AS _INTEGER64, a AS _UNSIGNED LONG, b AS _UNSIGNED _INTEGER64
DIM s AS SINGLE, d AS DOUBLE, x AS _FLOAT
i = 12345: l = 123456789: q = 1234567890123456789: a = 4294967295: b = 18446744073709551615~&&
s = 1.1: d = 1.1: x = 1.1
PRINT "CSNG int:"; CSNG(i); CSNG(l); CSNG(q); CSNG(a); CSNG(b)
PRINT "CDBL int:"; CDBL(i); CDBL(l); CDBL(q); CDBL(a); CDBL(b)
PRINT "CSNG float:"; CSNG(s); CSNG(d); CSNG(x)
PRINT "CDBL float:"; CDBL(s); CDBL(d); CDBL(x)
PRINT "CSNG expr:"; CSNG(d * 3); CSNG(1 / 3); CSNG(l) / 7; CSNG(i) * 1.1
PRINT "CDBL expr:"; CDBL(s * 3); CDBL(1 / 3); CDBL(l) / 7; CDBL(s) * 1.1
d = 0.1: PRINT "CSNG(0.1#) * 3:"; CSNG(d) * 3; "CDBL(0.1!) * 3:"; CDBL(s / 11) * 3
d = 1D+300: PRINT "CSNG 1D+300:"; CSNG(d)
d = -1D+300: PRINT "CSNG -1D+300:"; CSNG(d)
d = 3.4D+38: PRINT "CSNG 3.4D+38:"; CSNG(d)
x = 1D+300: PRINT "CSNG _FLOAT 1D+300:"; CSNG(x)
x = 1D+308: x = x * 10: PRINT "CDBL _FLOAT 1D+309:"; CDBL(x)
x = 2.5: PRINT "CDBL _FLOAT 2.5:"; CDBL(x); "CSNG:"; CSNG(x)
PRINT "NOT CSNG:"; NOT CSNG(0); NOT CDBL(2.5)
SYSTEM
bad:
PRINT "[error"; ERR; "]";
RESUME NEXT
