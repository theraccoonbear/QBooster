' Probes: ABS, SGN, INT, FIX, CINT, CLNG, LEN, STR$ and SIN on _BYTE, unsigned and _INTEGER64 values; negation and NOT result types; error 6 from CINT/CLNG of unsigned values; integer CONSTs with unsigned values.
$CONSOLE:ONLY
ON ERROR GOTO bad
DIM f AS _BYTE, d AS _UNSIGNED _BYTE, c AS _UNSIGNED INTEGER, i AS INTEGER
DIM a AS _UNSIGNED LONG, l AS LONG, b AS _UNSIGNED _INTEGER64, e AS _INTEGER64
CONST K1 = 4294967295~&, K2 = 18446744073709551615~&&, K3 = 200~%%, K4 = -5%%, K5 = 3000000000
f = -128: d = 200: c = 65535: i = -32768: a = 4294967295: l = -2147483647 - 1
b = 18446744073709551615~&&: e = -9223372036854775807 - 1
PRINT "ABS:"; ABS(f); ABS(d); ABS(c); ABS(i); ABS(a); ABS(l); ABS(b); ABS(e)
f = -100
PRINT "ABS byte -100:"; ABS(f)
PRINT "SGN:"; SGN(f); SGN(d); SGN(c); SGN(a); SGN(b); SGN(e)
d = 0: b = 0
PRINT "SGN zero:"; SGN(d); SGN(b)
d = 200: b = 18446744073709551615~&&
PRINT "INT/FIX:"; INT(f); FIX(d); INT(c); FIX(a); INT(b); FIX(e)
PRINT "LEN:"; LEN(f); LEN(d); LEN(c); LEN(a); LEN(b); LEN(e)
d = 100: c = 30000: a = 32767
PRINT "CINT ok:"; CINT(d); CINT(c); CINT(a); CINT(f)
a = 2147483647: b = 2147483647
PRINT "CLNG ok:"; CLNG(a); CLNG(b); CLNG(c)
c = 40000: PRINT "CINT uint 40000:"; CINT(c)
a = 32768: PRINT "CINT ulong 32768:"; CINT(a)
a = 2147483648: PRINT "CLNG ulong 2^31:"; CLNG(a)
b = 18446744073709551615~&&: PRINT "CINT u64 max:"; CINT(b)
PRINT "CLNG u64 max:"; CLNG(b)
e = -1: PRINT "CINT i64 -1:"; CINT(e); "CLNG:"; CLNG(e)
f = -3: d = 5: a = 7: b = 9: i = 3
PRINT "neg:"; -f; -d; -a; -b; -i
PRINT "STR$ neg:"; STR$(-d); STR$(-a); STR$(-b)
PRINT "SIN:"; SIN(-i); SIN(-d); SIN(d); SIN(a); SIN(b); SIN(f)
PRINT "NOT:"; NOT f; NOT d; NOT c; NOT a; NOT b; NOT e
PRINT "consts:"; K1; K2; K3; K4; K5; K1 + 1; K2 + 1
PRINT "literal neg:"; -1~&; -1~&&; -1~%%; -1~%
PRINT "STR$ literal:"; STR$(4294967295~&); STR$(-5%%); STR$(255~%%)
SYSTEM
bad:
PRINT "[error"; ERR; "]";
RESUME NEXT
