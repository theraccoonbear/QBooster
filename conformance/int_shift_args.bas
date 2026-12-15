' Probes: _SHL/_SHR with SINGLE and DOUBLE values and counts (rounded to even), _INTEGER64 and unsigned counts, CONST arguments, and the shift result in arithmetic, comparisons and stores into narrower types.
$CONSOLE:ONLY
CONST SH = 3, BIG = 4294967296
DIM s AS SINGLE, d AS DOUBLE, q AS _INTEGER64, a AS _UNSIGNED LONG, k AS _UNSIGNED _BYTE, i AS INTEGER, l AS LONG
s = 2.5: d = 3.5: q = 4: a = 5: k = 6
PRINT "float values:"; _SHL(s, 1); _SHL(d, 1); _SHR(1000.5, 2); _SHL(-1.5, 1)
PRINT "float counts:"; _SHL(1, s); _SHL(1, d); _SHR(1024, 2.5); _SHR(1024, 3.5)
PRINT "int counts:"; _SHL(1, q); _SHL(1, a); _SHL(1, k); _SHR(BIG, SH); _SHL(SH, SH)
PRINT "arith:"; _SHL(1, 4) + 1; _SHL(1, 4) - 17; _SHR(256, 4) * -1; _SHL(1, 63) + _SHL(1, 63)
PRINT "compare:"; (_SHL(1, 63) > 0); (_SHR(-1, 1) > 9223372036854775806); (_SHL(1, 4) = 16)
i = _SHL(1, 15): l = _SHL(3, 31): a = _SHL(7, 30)
PRINT "stores:"; i; l; a
PRINT "STR$:"; STR$(_SHL(1, 63)); STR$(_SHR(-1, 0))
PRINT "nested:"; _SHL(_SHR(4294967295~&, 16), 16); _SHR(_SHL(255, 60), 60)
SYSTEM
