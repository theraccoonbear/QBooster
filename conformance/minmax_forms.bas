' Probes: _MIN and _MAX with literals, expressions, CONSTs, array and TYPE elements, nested calls, equal and signed zero arguments, and the result in arithmetic, STR$, HEX$ and stores.
$CONSOLE:ONLY
TYPE TT
    a AS INTEGER
    b AS _UNSIGNED LONG
    c AS DOUBLE
END TYPE
CONST CI = 7, CF = 2.5, CU = 4000000000~&
DIM t AS TT, arr(3) AS SINGLE, i AS INTEGER, l AS LONG, s AS SINGLE, d AS DOUBLE, ub AS _UNSIGNED _BYTE
t.a = -3: t.b = 10: t.c = 1.25
arr(1) = 0.5: arr(2) = -0.75
i = 1000: l = -2: s = 1 / 3: d = 1 / 3: ub = 255
PRINT "literals:"; _MIN(1, 2); _MAX(1, 2); _MIN(-32768, 32767); _MAX(70000, -1); _MIN(1.5, 2); _MAX(1.5#, 2); _MIN(-1, 1~%%); _MAX(-1, 1~%)
PRINT "big:"; _MIN(9223372036854775807, -9223372036854775808); _MAX(18446744073709551615~&&, 1); _MIN(18446744073709551615~&&, -1&&)
PRINT "exprs:"; _MIN(i + 1, l); _MAX(i * 2, s); _MIN(1 / 3, s); _MAX(d, s); _MIN(-i, ub); _MAX(i \ 3, 333.5)
PRINT "consts:"; _MIN(CI, CF); _MAX(CI, CF); _MIN(CU, -1); _MAX(CU, l)
PRINT "elements:"; _MIN(t.a, t.b); _MAX(t.a, t.c); _MIN(arr(1), arr(2)); _MAX(arr(0), t.a); _MIN(arr(2), t.c)
PRINT "nested:"; _MIN(_MAX(i, l), 5); _MAX(_MIN(s, d), _MIN(1, 0)); _MIN(_MIN(1, 2), _MIN(3, -4))
PRINT "equal:"; _MIN(5, 5); _MAX(-0.5, -0.5); _MIN(0, -0); _MAX(-0!, 0!); _MIN(-0!, 0!); _MIN(0!, -0!)
PRINT "arith:"; _MIN(i, 3) + 1; _MAX(ub, 1) * 2; _MIN(s, 1) * 3; -_MAX(l, -5)
PRINT "STR$:"; STR$(_MIN(s, d)); STR$(_MAX(ub, 0)); "|"; HEX$(_MIN(-1, 0)); "|"; HEX$(_MIN(-1%%, 0~%%)); "|"; HEX$(_MAX(l, -10))
i = _MAX(2.5, 1): l = _MIN(-2.5, 0): ub = _MAX(300, 1)
PRINT "stores:"; i; l; ub
SYSTEM
