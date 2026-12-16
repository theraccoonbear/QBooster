' CONST: arithmetic on a _FLOAT CONST (an unsuffixed non-whole float whose 19-digit text has an exponent, and ## CONSTs) whose printed result depends on the x87 long double qb64pe computes in (the rest is in const_float_exp)
' requires: x87-long-double
$CONSOLE:ONLY
CONST TE = 1E-5
CONST TN = -2.5E-7
CONST TB = 1.5E+20
CONST TD = 1D-5
CONST TP = 0.00001
CONST TQ = 123456789012345678901.5
CONST TF = 1E-5 * 3
CONST TG = TE / 2
CONST TU = 0.1
CONST TX = 1.23456789
CONST TR = 0.0001
CONST TH = 1 / 3
CONST S1! = 1E-5
CONST S2# = 1E-5
CONST S3## = 1E-5
CONST S4# = 0.00001
CONST S5## = 0.1
CONST S6! = 16777217
CONST S7! = 0.1
CONST S8! = 1E+39
CONST S9! = 1.1
DIM i AS INTEGER, l AS LONG, q AS _INTEGER64, s AS SINGLE, d AS DOUBLE, f AS _FLOAT
DIM b AS _BYTE, ui AS _UNSIGNED INTEGER, ul AS _UNSIGNED LONG, uq AS _UNSIGNED _INTEGER64
i = 3: l = 3: q = 3: s = 3: d = 3: f = 3: b = 3: ui = 3: ul = 3: uq = 3
PRINT "1:"; TE / 3; TE * 7
PRINT "2:"; TN / 3
PRINT "4:"; TD / 3; TD * 7
PRINT "5:"; TP / 3; TP * 7
PRINT "6:"; TQ / 3; TQ * 7
PRINT "15:"; S3##; S3## / 3; S3## * 7; S3## + 1; S3## - 1
PRINT "17:"; S5##; S5## / 3; S5## * 7; S5## + 1; S5## - 1
PRINT "20:"; TE / i; TE / l; TE / q; TE / s; TE / d; TE / f
PRINT "21:"; TE / b; TE / ui; TE / ul; TE / uq; TE / 3!; TE / 3#
PRINT "23:"; TE * b; TE * ui; TE * ul; TE * uq; TE * 7!; TE * 7#
PRINT "28:"; TB \ 7; TB MOD 7
PRINT "29:"; TE * 3 = TF
s = TE: d = TE: f = TE
PRINT "30:"; d / 3; f / 3
PRINT "33:"; STR$(TE / 3); LEN(STR$(TE * 7))
SYSTEM
