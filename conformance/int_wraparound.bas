' Probes: wraparound on overflow for add, subtract, multiply and negate in every unsigned/64-bit/byte width, including the LCG step x * 1664525 + 1013904223 in _UNSIGNED LONG.
$CONSOLE:ONLY
DIM a AS _UNSIGNED LONG, b AS _UNSIGNED _INTEGER64, c AS _UNSIGNED INTEGER, d AS _UNSIGNED _BYTE
DIM e AS _INTEGER64, f AS _BYTE, s AS _UNSIGNED LONG, i AS LONG
a = 4294967295: a = a + 1: PRINT "ulong max+1:"; a
a = 0: a = a - 1: PRINT "ulong 0-1:"; a
a = 4294967295: a = a + 5: PRINT "ulong max+5:"; a
a = 65536: a = a * 65536: PRINT "ulong 65536*65536:"; a
a = 3000000000: a = a * 2: PRINT "ulong 3e9*2:"; a
a = 1: a = -a: PRINT "ulong -1 via negate:"; a
b = 18446744073709551615~&&: b = b + 1: PRINT "u64 max+1:"; b
b = 0: b = b - 1: PRINT "u64 0-1:"; b
b = 4294967296: b = b * 4294967296: PRINT "u64 2^32*2^32:"; b
b = 9223372036854775808~&&: b = b + b: PRINT "u64 2^63*2:"; b
b = 12345678901234567890~&&: b = b * 3: PRINT "u64 big*3:"; b
c = 65535: c = c + 1: PRINT "uint max+1:"; c
c = 0: c = c - 1: PRINT "uint 0-1:"; c
c = 300: c = c * 300: PRINT "uint 300*300:"; c
d = 255: d = d + 1: PRINT "ubyte max+1:"; d
d = 0: d = d - 1: PRINT "ubyte 0-1:"; d
d = 16: d = d * 16: PRINT "ubyte 16*16:"; d
d = 200: d = d + 100: PRINT "ubyte 200+100:"; d
e = 9223372036854775807: e = e + 1: PRINT "i64 max+1:"; e
e = -9223372036854775807 - 1: e = e - 1: PRINT "i64 min-1:"; e
e = 4294967296: e = e * 4294967296: PRINT "i64 2^32*2^32:"; e
e = 3037000500: e = e * e: PRINT "i64 3037000500^2:"; e
f = 127: f = f + 1: PRINT "byte max+1:"; f
f = -128: f = f - 1: PRINT "byte min-1:"; f
f = 100: f = f * 3: PRINT "byte 100*3:"; f
s = 12345
FOR i = 1 TO 5
    s = s * 1664525 + 1013904223
    PRINT "lcg"; i; ":"; s
NEXT i
s = 4294967295
s = s * 1664525 + 1013904223
PRINT "lcg from max:"; s
s = 2463534242~&
s = s * 2654435769~& : PRINT "ulong * golden:"; s
SYSTEM
