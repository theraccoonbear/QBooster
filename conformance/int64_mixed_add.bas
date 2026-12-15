' Probes: + - * with a LONG-range literal or LONG variable on one side and an _INTEGER64 literal or variable on the other, past the 32-bit range
$CONSOLE:ONLY
DIM q AS _INTEGER64, l AS LONG
q = -10: l = -2147483647
PRINT (-2147483647) + (-10&&)
PRINT 2147483647 + 1&&
PRINT 2147483647& + 1&&
PRINT 1&& + 2147483647
PRINT -2147483647 - 10&&
PRINT 2147483647 * 2&&
PRINT l + (-10&&)
PRINT l + q
PRINT l - 10&&
PRINT 2147483647 + q * (-1)
SYSTEM
