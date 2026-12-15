' Probes: the result type of integer operators across widths and signedness (when a result prints unsigned), EQV and IMP on unsigned values, comparisons of unsigned values with negative and float operands, and ^ with unsigned operands.
$CONSOLE:ONLY
DIM a AS _UNSIGNED LONG, b AS _UNSIGNED _INTEGER64, c AS _UNSIGNED INTEGER, d AS _UNSIGNED _BYTE
DIM e AS _INTEGER64, l AS LONG, s AS SINGLE
a = 4294967295: b = 18446744073709551615~&&: c = 65535: d = 255: e = -1: l = -1
PRINT "u64+ulong:"; b + a; "u64+uint:"; b + c; "u64+ubyte:"; b + d; "u64*u64:"; b * b
PRINT "u64+1:"; b + 1; "u64+1~&&:"; b + 1~&&; "u64-1~&:"; b - 1~&
PRINT "u64 AND ulong:"; b AND a; "u64 OR 1~&&:"; b OR 1~&&; "u64 XOR i64:"; b XOR e
PRINT "u64 \ 2~&&:"; b \ 2~&&; "u64 MOD 7~&:"; b MOD 7~&
PRINT "ulong+ulong:"; a + a; "ulong*ulong:"; a * a; "uint*uint:"; c * c; "ubyte*ubyte:"; d * d
PRINT "EQV:"; a EQV 0; d EQV 0; b EQV b; "IMP:"; a IMP 0; d IMP 0; b IMP 0
PRINT "cmp neg:"; (a > -1); (a = -1); (b > -1); (b = -1); (c > -1); (d > -1); (a > l); (b = e)
PRINT "cmp float:"; (a > 4294967294.5); (b > 1.8E+19); (b = 1.8446744073709552D+19); (d > 254.9)
a = 3000000000: s = 3E+09
PRINT "cmp single:"; (a = s); (a > s); (a < s)
PRINT "pow:"; a ^ 2; b ^ 2; d ^ 2; c ^ 0.5
PRINT "div:"; b / 2; a / 2; d / 2; -a / 2
SYSTEM
