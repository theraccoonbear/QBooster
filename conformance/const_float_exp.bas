' CONST: a non-whole float CONST without a suffix whose 19-digit text has an exponent (or is beyond 1E19) is _FLOAT, otherwise DOUBLE; a SINGLE CONST is held as a double; in arithmetic with each numeric type (the lines whose result needs an x87 long double are in const_float_exp_x87)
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
PRINT "1:"; TE; TE + 1; TE - 1
PRINT "2:"; TN; TN * 7; TN + 1; TN - 1
PRINT "3:"; TB; TB / 3; TB * 7; TB + 1; TB - 1
PRINT "4:"; TD; TD + 1; TD - 1
PRINT "5:"; TP; TP + 1; TP - 1
PRINT "6:"; TQ; TQ + 1; TQ - 1
PRINT "7:"; TF; TF / 3; TF * 7; TF + 1; TF - 1
PRINT "8:"; TG; TG / 3; TG * 7; TG + 1; TG - 1
PRINT "9:"; TU; TU / 3; TU * 7; TU + 1; TU - 1
PRINT "10:"; TX; TX / 3; TX * 7; TX + 1; TX - 1
PRINT "11:"; TR; TR / 3; TR * 7; TR + 1; TR - 1
PRINT "12:"; TH; TH / 3; TH * 7; TH + 1; TH - 1
PRINT "13:"; S1!; S1! / 3; S1! * 7; S1! + 1; S1! - 1
PRINT "14:"; S2#; S2# / 3; S2# * 7; S2# + 1; S2# - 1
PRINT "16:"; S4#; S4# / 3; S4# * 7; S4# + 1; S4# - 1
PRINT "18:"; S6!; S6! - 16777216; S6! + 1 - 16777216; S7! * 3; S7! = 0.1; S9! * S9!; S9! * 3
PRINT "19:"; S8!; S8! / 10; S7! / 3; S7! + S9!; S1! * 7 = 7E-5
PRINT "22:"; TE * i; TE * l; TE * q; TE * s; TE * d; TE * f
PRINT "24:"; i / TE; l * TE; q - TE; s + TE; d / TE; f * TE
PRINT "25:"; TE + i; TE - l; TE + q; TE - s; TE + d; TE - f
PRINT "26:"; TU / i; TU / l; TU / q; TU / s; TU / d; TU / f
PRINT "27:"; TU * b; TU * ui; TU * ul; TU * uq; TU * 7!; TU * 7#
PRINT "28:"; TE ^ 2; TU ^ 2; TE \ 1; TU * 30 MOD 7
PRINT "29:"; TE = 1E-5; TE = 0.00001#; TE < 1E-5; TU = 0.1; TU = 0.1#; TE * 3 = TF
s = TE: d = TE: f = TE
PRINT "30:"; s; d; f; d / 3
s = TU: d = TU: f = TU
PRINT "31:"; s; d; f; d / 3; f / 3
l = TB / 1E+15: q = TB / 1000: i = TE * 1E+5
PRINT "32:"; l; q; i
PRINT "33:"; STR$(TE); STR$(TU / 3); STR$(TB / 3)
SYSTEM
