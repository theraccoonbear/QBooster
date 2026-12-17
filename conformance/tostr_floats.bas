' _TOSTR$ of SINGLE and DOUBLE values (%.7G and %.16G with D for the exponent), of mixed expressions (the result's QB type picks the form), of INF, and the digits argument from -1 to 20
$CONSOLE:ONLY
ON ERROR GOTO bad
DIM s AS SINGLE, d AS DOUBLE, i AS INTEGER, l AS LONG, q AS _INTEGER64, k AS LONG
s = 3.1415927: d = 3.141592653589793#
PRINT "["; _TOSTR$(s); "]["; _TOSTR$(d); "]"
PRINT "["; _TOSTR$(0!); "]["; _TOSTR$(0#); "]["; _TOSTR$(-0.5!); "]["; _TOSTR$(-2.5#); "]"
PRINT "["; _TOSTR$(100000!); "]["; _TOSTR$(1234567!); "]["; _TOSTR$(12345678!); "]["; _TOSTR$(1E+20); "]"
PRINT "["; _TOSTR$(1.5E-10); "]["; _TOSTR$(0.0001!); "]["; _TOSTR$(0.00001!); "]"
PRINT "["; _TOSTR$(1D+300); "]["; _TOSTR$(1D-300); "]["; _TOSTR$(123456789012345678#); "]"
PRINT "["; _TOSTR$(1234567890123456#); "]["; _TOSTR$(12345678901234567#); "]["; _TOSTR$(0.1#); "]"
d = 1: d = d / 3
PRINT "["; _TOSTR$(d); "]["; _TOSTR$(d * 3); "]"
i = 7: l = 100000: q = 5
PRINT "["; _TOSTR$(s * 1.1); "]["; _TOSTR$(i + s); "]["; _TOSTR$(l + s); "]["; _TOSTR$(d + s); "]"
PRINT "["; _TOSTR$(i / 2); "]["; _TOSTR$(s / 3); "]["; _TOSTR$(SQR(2)); "]["; _TOSTR$(SQR(2#)); "]"
PRINT "["; _TOSTR$(CSNG(d)); "]["; _TOSTR$(CDBL(s)); "]["; _TOSTR$(_PI); "]["; _TOSTR$(_PI(2)); "]"
s = 1E+38: s = s * 10: d = 1D+308: d = d * 10
PRINT "["; _TOSTR$(s); "]["; _TOSTR$(-s); "]["; _TOSTR$(d); "]["; _TOSTR$(-d); "]"
s = 3.1415927: d = 3.141592653589793#
FOR k = -1 TO 20
    PRINT k; "["; _TOSTR$(s, k); "]["; _TOSTR$(d, k); "]["; _TOSTR$(1234.5678!, k); "]["; _TOSTR$(0.000123456789#, k); "]"
NEXT
PRINT "["; _TOSTR$(1E+20, 3); "]["; _TOSTR$(1D+300, 2); "]["; _TOSTR$(99.99!, 2); "]["; _TOSTR$(0.5#, 0); "]"
PRINT "["; _TOSTR$(d, 2.5); "]["; _TOSTR$(d, 3.5); "]["; _TOSTR$(d, -0.4); "]"
SYSTEM
bad:
PRINT "(error"; ERR; ")";
RESUME NEXT
