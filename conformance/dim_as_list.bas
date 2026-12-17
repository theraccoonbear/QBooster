' DIM AS type name, name(bounds), ...: one type for every name of the list, for each type
$CONSOLE:ONLY
TYPE pair
    x AS LONG
    y AS STRING * 2
END TYPE
DIM AS INTEGER i1, i2(2)
DIM AS LONG l1, l2(1 TO 3)
DIM AS SINGLE s1, s2(1)
DIM AS DOUBLE d1, d2(1)
DIM AS _FLOAT f1, f2(1)
DIM AS _BYTE b1, b2(1)
DIM AS _INTEGER64 q1, q2(1)
DIM AS _OFFSET o1, o2(1)
DIM AS _UNSIGNED _BYTE ub1, ub2(1)
DIM AS _UNSIGNED INTEGER ui1, ui2(1)
DIM AS _UNSIGNED LONG ul1, ul2(1)
DIM AS _UNSIGNED _INTEGER64 uq1, uq2(1)
DIM AS _UNSIGNED _OFFSET uo1, uo2(1)
DIM AS STRING t1, t2(1)
DIM AS STRING * 4 fs1, fs2(1)
DIM AS pair p1, p2(1)
i1 = 32767: i2(2) = -32768: l1 = 2147483647: l2(3) = -2147483648
s1 = 1.5: s2(1) = 1 / 3: d1 = 2.25: d2(1) = 1 / 3: f1 = 3: f2(1) = 4
b1 = 127: b2(1) = 128: q1 = 9223372036854775807: q2(1) = -1: o1 = 5: o2(1) = 6
ub1 = 255: ub2(1) = 256: ui1 = 65535: ui2(1) = -1: ul1 = 4294967295: ul2(1) = -1
uq1 = 18446744073709551615: uq2(1) = 7: uo1 = 8: uo2(1) = 9
t1 = "var": t2(1) = "len": fs1 = "abcdef": fs2(1) = "x"
p1.x = 10: p1.y = "pq": p2(1).x = 11: p2(1).y = "r"
PRINT i1; i2(2); l1; l2(3)
PRINT s1; s2(1); d1; d2(1); f1; f2(1)
PRINT b1; b2(1); q1; q2(1); o1; o2(1)
PRINT ub1; ub2(1); ui1; ui2(1); ul1; ul2(1)
PRINT uq1; uq2(1); uo1; uo2(1)
PRINT "["; t1; "]["; t2(1); "]["; fs1; "]["; fs2(1); "]"; LEN(fs1); LEN(fs2(1))
PRINT p1.x; "["; p1.y; "]"; p2(1).x; "["; p2(1).y; "]"
PRINT LBOUND(l2); UBOUND(l2); UBOUND(i2)
PRINT LEN(i1); LEN(l1); LEN(s1); LEN(d1); LEN(b1); LEN(q1); LEN(ub1); LEN(ui1); LEN(ul1); LEN(uq1)
SYSTEM
