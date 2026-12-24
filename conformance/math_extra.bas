' _ACOS _HYPOT _SINH _COSH _TANH _ASINH _ACOSH _ATANH _D2R _D2G _R2D _R2G _G2D _G2R _ARCSEC _ARCCSC _ARCCOT _SECH _CSCH _COTH _SEC _CSC _COT: exact-valued results, argument types, error 5 (the libm last-bit values: math_extra_libm; the NaN signs: math_extra_nan)
$CONSOLE:ONLY
ON ERROR GOTO bad
DIM i AS INTEGER, l AS LONG, q AS _INTEGER64, s AS SINGLE, d AS DOUBLE, f AS _FLOAT
i = 90: l = 180: q = 360: s = 45: d = 100: f = 200
PRINT _ACOS(1); _ACOS(i - 89); _ACOS(s - 44); _ACOS(d / 100); _ACOS(f / 200)
PRINT _HYPOT(3, 4); _HYPOT(i, q); _HYPOT(s, d); _HYPOT(0, 0); _HYPOT(-5, 12); _HYPOT(f, l)
PRINT _SINH(0); _SINH(i - 90); _COSH(0); _COSH(l - 180); _TANH(0); _TANH(s - 45)
PRINT _ASINH(0); _ASINH(q - 360); _ACOSH(1); _ACOSH(d / 100); _ATANH(0); _ATANH(f - 200)
PRINT _D2R(0); _D2R(180); _D2R(i); _D2R(l); _D2R(q); _D2R(s); _D2R(d); _D2R(f); _D2R(-90.5)
PRINT _D2G(90); _D2G(i); _D2G(s); _D2G(d); _D2G(f); _D2G(-45)
PRINT _R2D(1); _R2D(i); _R2D(s); _R2D(d); _R2D(f); _R2D(-2)
PRINT _R2G(1); _R2G(i); _R2G(s); _R2G(d); _R2G(f); _R2G(-2)
PRINT _G2D(100); _G2D(i); _G2D(s); _G2D(d); _G2D(f); _G2D(-50)
PRINT _G2R(100); _G2R(i); _G2R(s); _G2R(d); _G2R(f); _G2R(-50)
PRINT _ARCSEC(1); _ARCSEC(-1); _ARCCSC(1); _ARCCOT(0)
PRINT _SECH(0); _COTH(0)
PRINT _SEC(0); _SEC(i - 90)
x = _D2R(90): PRINT x
y# = _R2D(1): PRINT y#
z## = _G2D(100): PRINT z##
errno = 0: PRINT _ARCSEC(0.5): PRINT errno
errno = 0: PRINT _ARCCSC(-0.5): PRINT errno
errno = 0: PRINT _SECH(100): PRINT errno
errno = 0: PRINT _CSCH(100): PRINT errno
errno = 0: PRINT _COTH(50): PRINT errno
errno = 0: PRINT _CSC(0): PRINT errno
errno = 0: PRINT _COT(0): PRINT errno
errno = 0: PRINT _CSCH(0): PRINT errno
PRINT "end"
SYSTEM
bad:
errno = ERR
RESUME NEXT
