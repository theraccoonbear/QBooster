' Floating-point arithmetic and mixed types
$CONSOLE:ONLY
DIM a AS SINGLE, d AS DOUBLE, i AS INTEGER
a = 7.9: d = 7.9: i = 7
PRINT a \ 2; d \ 2; 7.9 \ 2; a MOD 2; d MOD 3
PRINT 7.5 MOD 2; 2.5 \ 1; 3.5 \ 1; -2.5 \ 1; 8.5 MOD 3
PRINT a * 1.1; a / 2; d / 2; a + d; d * a
PRINT i * 1.5; i / a; a ^ 2; a ^ 0.5; d ^ 2
PRINT 0.1 + 0.2; 0.1# + 0.2#; 1.1 * 1.1; 1.1# * 1.1#
a = 0.1: d = a: PRINT d
d = 0.1: a = d: PRINT a
a = 1 / 3: d = 1 / 3: PRINT a * 3; d * 3; a = d
PRINT 1E+20 * 1E+20; 1D+200 * 1D+200 / 1D+200
SYSTEM
