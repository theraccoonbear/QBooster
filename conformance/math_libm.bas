' ATN(2) and _ASIN(0.5) for INTEGER, LONG, SINGLE and DOUBLE arguments: results whose last bit differs between C math libraries; the sign of the NaN _ASIN(2) gives (positive from glibc, negative from musl on x86-64)
' requires: glibc-libm
$CONSOLE:ONLY
DIM i AS INTEGER, l AS LONG, s AS SINGLE, d AS DOUBLE
i = 2: l = 2: s = 2: d = 2
PRINT ATN(i); ATN(l); ATN(s); ATN(d)
PRINT _ASIN(0.5); _ASIN(s / 4); _ASIN(1); _ASIN(d / 4)
PRINT _ASIN(2)
SYSTEM
