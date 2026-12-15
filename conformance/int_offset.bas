' Probes: _OFFSET and _UNSIGNED _OFFSET (AS and %& ~%& suffixes): storage, LEN, the result types of + - * / \ MOD AND with integer and float operands, comparisons, NOT and negation.
$CONSOLE:ONLY
DIM o AS _OFFSET, u AS _UNSIGNED _OFFSET, l AS LONG, s AS SINGLE, b AS _UNSIGNED _INTEGER64
DIM p%&, q~%&
o = 5: u = 7: l = -3: s = 2.5
p%& = -9223372036854775807 - 1: q~%& = 18446744073709551615~&&
PRINT "values:"; o; u; p%&; q~%&; LEN(o); LEN(u); LEN(p%&); LEN(q~%&)
PRINT "add:"; o + 1; u + 1; o + u; u + l; u - 10; o - 10; q~%& + 1
PRINT "mul:"; o * 3; u * 3; o * 2.5; u * 2.5; o * s; o * 2.4; o * 2.6
PRINT "div:"; o / 2; u / 2; o / 3; 10 / o; o / 2.5; u / 4
PRINT "idiv mod:"; o \ 2; u \ 2; o MOD 3; u MOD 3; o \ 2.5; u MOD 2.5
PRINT "and or:"; o AND 4; u OR 8; o XOR u; NOT o; NOT u; -o; -u
PRINT "float add:"; o + 1.5; u + 1.5; o - 2.5; o + 0.5; u + s
PRINT "cmp:"; o > 4; o > 5.4; o < 5.5; o = 5; u > o; q~%& > 0; p%& < 0
o = 3.5: u = 4.5: PRINT "store float:"; o; u
b = 18446744073709551615~&&: u = b: o = b
PRINT "store u64:"; u; o
o = -1: u = o: PRINT "store neg:"; u; o
PRINT "mixed u64:"; b + u; b + o; u + 1~&&
SYSTEM
