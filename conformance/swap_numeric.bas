' SWAP of two variables of each numeric type, a variable with itself, and swaps in a SUB through parameters
$CONSOLE:ONLY
DIM b1 AS _BYTE, b2 AS _BYTE
b1 = -5: b2 = 100: SWAP b1, b2: PRINT b1; b2
DIM ub1 AS _UNSIGNED _BYTE, ub2 AS _UNSIGNED _BYTE
ub1 = 255: ub2 = 1: SWAP ub1, ub2: PRINT ub1; ub2
DIM i1 AS INTEGER, i2 AS INTEGER
i1 = -32768: i2 = 32767: SWAP i1, i2: PRINT i1; i2
DIM ui1 AS _UNSIGNED INTEGER, ui2 AS _UNSIGNED INTEGER
ui1 = 65535: ui2 = 2: SWAP ui1, ui2: PRINT ui1; ui2
DIM l1 AS LONG, l2 AS LONG
l1 = -2147483648: l2 = 7: SWAP l1, l2: PRINT l1; l2
DIM ul1 AS _UNSIGNED LONG, ul2 AS _UNSIGNED LONG
ul1 = 4294967295: ul2 = 3: SWAP ul1, ul2: PRINT ul1; ul2
DIM q1 AS _INTEGER64, q2 AS _INTEGER64
q1 = -9223372036854775807: q2 = 11: SWAP q1, q2: PRINT q1; q2
DIM uq1 AS _UNSIGNED _INTEGER64, uq2 AS _UNSIGNED _INTEGER64
uq1 = 18446744073709551615: uq2 = 13: SWAP uq1, uq2: PRINT uq1; uq2
DIM s1 AS SINGLE, s2 AS SINGLE
s1 = 1.5: s2 = -0.1: SWAP s1, s2: PRINT s1; s2
DIM d1 AS DOUBLE, d2 AS DOUBLE
d1 = 1 / 3: d2 = -2.5D+100: SWAP d1, d2: PRINT d1; d2
DIM f1 AS _FLOAT, f2 AS _FLOAT
f1 = 0.25: f2 = -1E+30: SWAP f1, f2: PRINT f1; f2
DIM o1 AS _OFFSET, o2 AS _OFFSET
o1 = -1: o2 = 17: SWAP o1, o2: PRINT o1; o2
DIM uo1 AS _UNSIGNED _OFFSET, uo2 AS _UNSIGNED _OFFSET
uo1 = 19: uo2 = 23: SWAP uo1, uo2: PRINT uo1; uo2
' suffixed names, no DIM
a% = 1: b% = 2: SWAP a%, b%: PRINT a%; b%
a& = 3: b& = 4: SWAP a&, b&: PRINT a&; b&
a! = 5.5: b! = 6.5: SWAP a!, b!: PRINT a!; b!
a# = 7.25: b# = 8.25: SWAP a#, b#: PRINT a#; b#
a~%% = 200: b~%% = 9: SWAP a~%%, b~%%: PRINT a~%%; b~%%
c = 10: d = 20: SWAP c, d: PRINT c; d
' the same variable on both sides
l1 = 42: SWAP l1, l1: PRINT l1
s1 = 4.5: SWAP s1, s1: PRINT s1
' through parameters
i1 = 100: i2 = 200: SwapInts i1, i2: PRINT i1; i2
d1 = 1.25: d2 = 2.5: SwapDoubles d1, d2: PRINT d1; d2
' a shared variable in a SUB
DIM SHARED g1 AS LONG, g2 AS LONG
g1 = 31: g2 = 37: SwapShared: PRINT g1; g2
SYSTEM

SUB SwapInts (x AS INTEGER, y AS INTEGER)
    SWAP x, y
END SUB

SUB SwapDoubles (x AS DOUBLE, y AS DOUBLE)
    DIM t AS DOUBLE
    t = 9.75
    SWAP t, x
    SWAP y, t
END SUB

SUB SwapShared
    SWAP g1, g2
END SUB
