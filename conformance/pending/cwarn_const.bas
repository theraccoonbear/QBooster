' Probes: constant expressions whose generated C draws compiler warnings: out-of-range comparisons, self-comparison, wrapping constant arithmetic and stores of out-of-range constants (pending: #32)
$CONSOLE:ONLY
DIM i AS INTEGER, l AS LONG, ri AS INTEGER, rl AS LONG
i = 5: l = 7
PRINT CLNG(3.5) > 2147483649
PRINT 32770 * (-(l > 2147483650))
PRINT -(i <= i)
PRINT i < i
PRINT 65536& * 65533
PRINT 2147483648&& * 9223372036854775807 MOD (-2)
rl = -1000000000001: PRINT rl
rl = -2147483649&&: PRINT rl
ri = (1000000000002 + (-4)) \ 3: PRINT ri
ri = -2147483646: PRINT ri
SYSTEM
