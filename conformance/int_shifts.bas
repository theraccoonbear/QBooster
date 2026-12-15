' Probes: _SHL and _SHR on signed and unsigned values of every width (byte, integer, long, _INTEGER64): arithmetic vs logical right shift, bits shifted out, shift counts equal to and beyond the width, and the result type.
$CONSOLE:ONLY
DIM ub AS _UNSIGNED _BYTE, sb AS _BYTE, ui AS _UNSIGNED INTEGER, si AS INTEGER
DIM ul AS _UNSIGNED LONG, sl AS LONG, u6 AS _UNSIGNED _INTEGER64, s6 AS _INTEGER64
DIM k AS LONG
ub = 129: sb = -127
PRINT "ubyte 129: shl1"; _SHL(ub, 1); "shr1"; _SHR(ub, 1); "shl7"; _SHL(ub, 7); "shr7"; _SHR(ub, 7)
PRINT "byte -127: shl1"; _SHL(sb, 1); "shr1"; _SHR(sb, 1); "shr7"; _SHR(sb, 7)
ui = 40961: si = -24575
PRINT "uint 40961: shl1"; _SHL(ui, 1); "shr1"; _SHR(ui, 1); "shr15"; _SHR(ui, 15)
PRINT "int -24575: shl1"; _SHL(si, 1); "shr1"; _SHR(si, 1); "shr15"; _SHR(si, 15)
ul = 3000000001~&: sl = -1294967295
PRINT "ulong 3000000001: shl1"; _SHL(ul, 1); "shr1"; _SHR(ul, 1); "shl13"; _SHL(ul, 13); "shr17"; _SHR(ul, 17); "shr31"; _SHR(ul, 31)
PRINT "long -1294967295: shl1"; _SHL(sl, 1); "shr1"; _SHR(sl, 1); "shr31"; _SHR(sl, 31)
sl = -1: PRINT "long -1: shr1"; _SHR(sl, 1); "shr16"; _SHR(sl, 16); "shr31"; _SHR(sl, 31)
u6 = 9223372036854775809~&&: s6 = -9223372036854775807
PRINT "u64 2^63+1: shl1"; _SHL(u6, 1); "shr1"; _SHR(u6, 1); "shr63"; _SHR(u6, 63); "shl32"; _SHL(u6, 32)
PRINT "i64 -(2^63-1): shl1"; _SHL(s6, 1); "shr1"; _SHR(s6, 1); "shr63"; _SHR(s6, 63)
s6 = -1: PRINT "i64 -1: shr1"; _SHR(s6, 1); "shr32"; _SHR(s6, 32)
u6 = 1: PRINT "u64 1: shl63"; _SHL(u6, 63); "shl62"; _SHL(u6, 62)
u6 = 18446744073709551615~&&: PRINT "u64 max: shr32"; _SHR(u6, 32); "shl32"; _SHL(u6, 32); "shr1"; _SHR(u6, 1)
PRINT "count 0:"; _SHL(ul, 0); _SHR(ul, 0); _SHL(sl, 0); _SHR(sl, 0)
ul = 1
FOR k = 0 TO 33
    PRINT "ulong 1 shl"; k; "="; _SHL(ul, k); " ";
    IF k MOD 2 = 1 THEN PRINT
NEXT k
ul = 4294967295~&
FOR k = 28 TO 34
    PRINT "ulong max shr"; k; "="; _SHR(ul, k)
NEXT k
sl = 1
FOR k = 30 TO 33
    PRINT "long 1 shl"; k; "="; _SHL(sl, k)
NEXT k
sl = -1
FOR k = 31 TO 33
    PRINT "long -1 shr"; k; "="; _SHR(sl, k)
NEXT k
u6 = 1
FOR k = 62 TO 65
    PRINT "u64 1 shl"; k; "="; _SHL(u6, k)
NEXT k
u6 = 18446744073709551615~&&
FOR k = 62 TO 65
    PRINT "u64 max shr"; k; "="; _SHR(u6, k)
NEXT k
ub = 1
FOR k = 6 TO 9
    PRINT "ubyte 1 shl"; k; "="; _SHL(ub, k)
NEXT k
ub = 255
FOR k = 6 TO 9
    PRINT "ubyte 255 shr"; k; "="; _SHR(ub, k)
NEXT k
si = -1
FOR k = 14 TO 17
    PRINT "int -1 shr"; k; "="; _SHR(si, k)
NEXT k
PRINT "result type of _SHL on ulong 1: "; _SHL(ul, 31) AND 1
ul = 1: u6 = _SHL(ul, 40): PRINT "ulong 1 shl40 into u64:"; u6
ul = _SHL(1~&, 31): PRINT "unsuffixed-count literal shl:"; ul
u6 = _SHL(1~&&, 40): PRINT "u64 literal shl40:"; u6
PRINT "const exprs:"; _SHL(1, 4); _SHR(256, 4); _SHL(255~%%, 4); _SHR(-16, 2)
PRINT "negative count:"; _SHL(ul, -1)
SYSTEM
