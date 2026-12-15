' Probes: every declaration form and suffix of the unsigned/64-bit/byte integer types: ranges, LEN, and assignment of out-of-range values (wraparound), printed via PRINT and STR$.
$CONSOLE:ONLY
DIM a AS _UNSIGNED LONG, b AS _UNSIGNED _INTEGER64, c AS _UNSIGNED INTEGER, d AS _UNSIGNED _BYTE
DIM e AS _INTEGER64, f AS _BYTE
DIM g~&, h~&&, i~%, j~%%, k&&, l%%
a = 4294967295: b = 18446744073709551615~&&: c = 65535: d = 255
e = 9223372036854775807: f = 127
PRINT "max:", a, b, c, d
PRINT "max signed:", e, f
a = -1: b = -1: c = -1: d = -1
PRINT "neg to unsigned:", a, b, c, d
e = -9223372036854775807 - 1: f = -128
PRINT "min signed:", e, f
g~& = 4294967295: h~&& = 18446744073709551615~&&: i~% = 65535: j~%% = 255: k&& = 9223372036854775807: l%% = -128
PRINT "suffix vars:", g~&, h~&&, i~%, j~%%, k&&, l%%
PRINT "STR$:", STR$(a); "|"; STR$(b); "|"; STR$(c); "|"; STR$(d); "|"; STR$(e); "|"; STR$(f)
PRINT "LEN of types:", LEN(a), LEN(b), LEN(c), LEN(d), LEN(e), LEN(f)
a = 4294967296: PRINT "a = 2^32 ->"; a
c = 65536: PRINT "c = 65536 ->"; c
d = 256: PRINT "d = 256 ->"; d
d = 257: PRINT "d = 257 ->"; d
f = 128: PRINT "f = 128 ->"; f
f = 255: PRINT "f = 255 ->"; f
f = 200: PRINT "f = 200 ->"; f
PRINT "literal suffixes:", 4294967295~&, 18446744073709551615~&&, 65535~%, 255~%%, 9223372036854775807&&, -128%%
PRINT "VAL big:", VAL("18446744073709551615"), VAL("4294967295")
SYSTEM
