' Library functions of constants with more arithmetic on their results, and products that differ when they are rounded together with a sum: a compiler that evaluates or fuses them gives other digits (scripts/web-kit-test.sh and web-run-test.mjs compile this for a page; #734)
' requires: glibc-libm
$CONSOLE:ONLY
DIM x AS DOUBLE, y AS DOUBLE, s AS SINGLE, t AS SINGLE, l AS LONG, i AS INTEGER, q AS _INTEGER64
PRINT ATN(1#) * ATN(1#) - .6168502750680849#
PRINT SIN(1#) * 3 - 2.524412954423689#
PRINT 2.524412954423689# - SIN(1#) * 3
PRINT COS(1!) * 3! - 1.620907!
PRINT SQR(2#) * SQR(2#) - 2
PRINT EXP(1#) * EXP(1#) + 1#; LOG(3#) * 7# - 7.690286020676768#
PRINT ABS(-1.1#) * 1.1# - 1.21#; INT(2.7#) * 3 - 6; FIX(-2.7#) * .1# + .2#
PRINT CLNG(SIN(1#) * 1000#); CSNG(1# / 3#); CDBL(1! / 3!); CLNG(2.5#); CINT(3.5#); 2 ^ .5
x = 1 + 1 / 134217728#: y = 1 - 1 / 134217728#: s = 1 + 1 / 8192: t = 1 - 1 / 8192
PRINT x * y - 1; 1 - x * y; s * t - 1; 1 - s * t
x = .1#: s = .1
PRINT x * x - .01#; s * s - .01; .01# - x * x; x * 3 - .3#; s = .1#; s < .1#; x * 3 = .3#
l = 2147483647: i = 32767: q = 9223372036854775807&&
l = l + 1: i = i + 1: q = q + 1
PRINT l; i; q; 65536& * 65536&; l * l - 1; -7 \ 2; -7 MOD 3
IF ATN(1#) * 4 = 3.141592653589793# THEN PRINT "equal" ELSE PRINT "not equal"
SYSTEM
