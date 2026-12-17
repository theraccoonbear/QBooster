' CONST: the ROOT operator with inexact results, which depend on the x87 long double and the C library's powl (the rest is in const_root)
' requires: x87-long-double glibc-libm
$CONSOLE:ONLY
CONST a = 20 ROOT 3, b = 27 ROOT 3, c = -27 ROOT 3, d = (-27) ROOT 3, e = 2 ROOT 3 ROOT 2
PRINT a; b; c; d; e
CONST f = 8 ROOT 3 + 1, g = 2 * 8 ROOT 3, h = 9 ROOT 2 ^ 2, i = 2 ^ 6 ROOT 2, j = 10 ROOT 3
PRINT f; g; h; i; j
CONST k = (-8) ROOT -3, l = 2 ROOT 0.3, m = (-2) ROOT 0.3, n = 1E300 ROOT 7, o = 0.5 ROOT 3
PRINT k; l; m; n; o
CONST o2# = 27 ROOT 3, p& = 26 ROOT 3, q! = 10 ROOT 3, r## = 2 ROOT 2, s~% = 1000 ROOT 3
PRINT o2#; p&; q!; r##; s~%
PRINT a * 3; j / 2; r## * r##; b + 0
SYSTEM
