' Probes: unsigned variables compared with constants and constant expressions (u~&& < 0 with u = 2^63, ~& against negative constants, narrow unsigned against out-of-range constants) and with themselves; results as C converts them, generated C free of warnings
$CONSOLE:ONLY
DIM u AS _UNSIGNED _INTEGER64, l AS _UNSIGNED LONG, b AS _UNSIGNED _BYTE, w AS _UNSIGNED INTEGER
u = 9223372036854775808~&&
PRINT u < 0, u > 0, u = 0, u <> 0
PRINT 0 > u, 0 < u, 0 <= u
PRINT u < 1 - 1, u > 2 - 3, u >= -1, u < -1
PRINT u > 9223372036854775807, u > 9223372036854775807 - 1
l = 4294967295~&
PRINT l < 0, l > -1, l = -1, l > 1 - 2
PRINT l < 4294967296, -1 < l
b = 255
PRINT b > -1, b < 256, b = 255, b > 1 - 2
w = 65535
PRINT w > -1, w < 65536, w > 2 - 3
PRINT u = u, l <= l, b >= b, w <> w
SYSTEM
