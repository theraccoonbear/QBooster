' Probes: _CAST of SINGLE, DOUBLE and _FLOAT values outside the target type's range, to every integer type, from variables and expressions (x86-64's truncating conversions: the width's minimum out of range, then the low bits). Out-of-range literals are left out: g++ folds their cast at compile time, and qb64pe's output for them differs between g++ versions.
$CONSOLE:ONLY
DIM v(12) AS DOUBLE
v(1) = 123456.789#: v(2) = -123456.789#: v(3) = 3000000000#: v(4) = -3000000000#
v(5) = 5000000000#: v(6) = -5000000000#: v(7) = 1E+19: v(8) = -1E+19
v(9) = 2E+19: v(10) = 1E+30: v(11) = -1E+30: v(12) = 9.3E+18
DIM d AS DOUBLE, s AS SINGLE, f AS _FLOAT, i AS INTEGER
FOR i = 1 TO 12
    d = v(i): s = v(i): f = v(i)
    PRINT "D"; i; _CAST(_BYTE, d); _CAST(_UNSIGNED _BYTE, d); _CAST(INTEGER, d); _CAST(_UNSIGNED INTEGER, d); _CAST(LONG, d); _CAST(_UNSIGNED LONG, d); _CAST(_INTEGER64, d); _CAST(_UNSIGNED _INTEGER64, d); _CAST(_OFFSET, d); _CAST(_UNSIGNED _OFFSET, d)
    PRINT "S"; i; _CAST(_BYTE, s); _CAST(_UNSIGNED _BYTE, s); _CAST(INTEGER, s); _CAST(_UNSIGNED INTEGER, s); _CAST(LONG, s); _CAST(_UNSIGNED LONG, s); _CAST(_INTEGER64, s); _CAST(_UNSIGNED _INTEGER64, s); _CAST(_OFFSET, s); _CAST(_UNSIGNED _OFFSET, s)
    PRINT "F"; i; _CAST(_BYTE, f); _CAST(_UNSIGNED _BYTE, f); _CAST(INTEGER, f); _CAST(_UNSIGNED INTEGER, f); _CAST(LONG, f); _CAST(_UNSIGNED LONG, f); _CAST(_INTEGER64, f); _CAST(_UNSIGNED _INTEGER64, f); _CAST(_OFFSET, f); _CAST(_UNSIGNED _OFFSET, f)
NEXT
PRINT "E"; _CAST(INTEGER, d * 2); _CAST(_UNSIGNED LONG, s - 1); _CAST(_BYTE, f + 1)
SYSTEM
