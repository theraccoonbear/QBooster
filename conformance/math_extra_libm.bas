' _ACOS _HYPOT _SINH _COSH _TANH _ASINH _ACOSH _ATANH _ARCSEC _ARCCSC _ARCCOT _SECH _CSCH _COTH _SEC _CSC _COT: results whose last bit differs between C math libraries, for INTEGER, LONG, SINGLE, DOUBLE and _FLOAT arguments, and the NaN signs of out-of-domain arguments
' requires: glibc-libm
$CONSOLE:ONLY
DIM i AS INTEGER, l AS LONG, q AS _INTEGER64, s AS SINGLE, d AS DOUBLE, f AS _FLOAT
i = 2: l = 2: q = 2: s = 2: d = 2: f = 2
PRINT _ACOS(0.5); _ACOS(s / 4); _ACOS(d / 4); _ACOS(f / 4); _ACOS(-1); _ACOS(0)
PRINT _ACOS(2)
PRINT _HYPOT(1, 1); _HYPOT(s, d); _HYPOT(s, s); _HYPOT(i, l); _HYPOT(q, f); _HYPOT(1.5, 2.5)
PRINT _SINH(1); _SINH(i); _SINH(l); _SINH(q); _SINH(s); _SINH(d); _SINH(f); _SINH(-0.5)
PRINT _COSH(1); _COSH(i); _COSH(l); _COSH(q); _COSH(s); _COSH(d); _COSH(f); _COSH(-0.5)
PRINT _TANH(1); _TANH(i); _TANH(l); _TANH(q); _TANH(s); _TANH(d); _TANH(f); _TANH(-0.5)
PRINT _ASINH(1); _ASINH(i); _ASINH(l); _ASINH(q); _ASINH(s); _ASINH(d); _ASINH(f); _ASINH(-0.5)
PRINT _ACOSH(2); _ACOSH(i); _ACOSH(l); _ACOSH(q); _ACOSH(s); _ACOSH(d); _ACOSH(f)
PRINT _ACOSH(0.5)
PRINT _ATANH(0.5); _ATANH(s / 4); _ATANH(d / 4); _ATANH(f / 4); _ATANH(-0.25)
PRINT _ATANH(2)
PRINT _ARCSEC(2); _ARCSEC(i); _ARCSEC(s); _ARCSEC(d); _ARCSEC(f); _ARCSEC(-3)
PRINT _ARCCSC(2); _ARCCSC(i); _ARCCSC(s); _ARCCSC(d); _ARCCSC(f); _ARCCSC(-3)
PRINT _ARCCOT(1); _ARCCOT(i); _ARCCOT(l); _ARCCOT(q); _ARCCOT(s); _ARCCOT(d); _ARCCOT(f); _ARCCOT(-1)
PRINT _SECH(1); _SECH(i); _SECH(s); _SECH(d); _SECH(f); _SECH(-1)
PRINT _CSCH(1); _CSCH(i); _CSCH(s); _CSCH(d); _CSCH(f); _CSCH(-1)
PRINT _COTH(1); _COTH(i); _COTH(s); _COTH(d); _COTH(f); _COTH(-1)
PRINT _SEC(1); _SEC(i); _SEC(l); _SEC(q); _SEC(s); _SEC(d); _SEC(f); _SEC(-1)
PRINT _CSC(1); _CSC(i); _CSC(l); _CSC(q); _CSC(s); _CSC(d); _CSC(f); _CSC(-1)
PRINT _COT(1); _COT(i); _COT(l); _CSC(q); _COT(s); _COT(d); _COT(f); _COT(-1)
SYSTEM
