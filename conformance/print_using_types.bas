' PRINT USING of every numeric type: integer and unsigned extremes, SINGLE against DOUBLE rounding of the same decimal, exact ties, negative zero, long fractions, _FLOAT values exact in any long double, CONST and expression types
$CONSOLE:ONLY
DIM b AS _BYTE, ub AS _UNSIGNED _BYTE, i AS INTEGER, ui AS _UNSIGNED INTEGER
DIM l AS LONG, ul AS _UNSIGNED LONG, q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64
DIM o AS _OFFSET, uo AS _UNSIGNED _OFFSET
DIM s AS SINGLE, d AS DOUBLE, f AS _FLOAT
b = -128: ub = 255: i = -32768: ui = 65535
l = -2147483648: ul = 4294967295
PRINT USING "[####] [###] [######] [#####]"; b; ub; i; ui
PRINT USING "[###########] [##########]"; l; ul
q = -9223372036854775807 - 1
PRINT USING "[####################]"; q
PRINT USING "[###################]"; q
q = 9223372036854775807
PRINT USING "[####################]"; q
PRINT USING "[#.##^^^^]"; q
PRINT USING "[#,###,###,###,###,###,###,###]"; q
uq = 0: uq = uq - 1
PRINT USING "[####################]"; uq
PRINT USING "[###################]"; uq
PRINT USING "[#.##^^^^^]"; uq
o = -5: uo = 7
PRINT USING "[###] [###]"; o; uo
PRINT USING "[##.##]"; i
PRINT USING "[##.##]"; 7
s = 2.675: d = 2.675#
PRINT USING "[#.##] [#.##]"; s; d
s = 1.005: d = 1.005#
PRINT USING "[#.##] [#.##]"; s; d
s = 0.125: d = 0.125#
PRINT USING "[#.##] [#.##]"; s; d
s = 2.5: d = 2.5#
PRINT USING "[#] [#]"; s; d
s = -2.5: d = -0.125#
PRINT USING "[##] [#.##]"; s; d
s = 0.1: d = 0.1#
PRINT USING "[#.####################]"; s
PRINT USING "[#.####################]"; d
s = 16777216: d = 123456789012345678#
PRINT USING "[##########]"; s
PRINT USING "[###################]"; d
d = 1D+300
PRINT USING "[#.##^^^^^]"; d
s = 0: s = -s
d = 0: d = -d
PRINT USING "[##.##] [##.##]"; s; d
PRINT USING "[#.##^^^^] [#.##^^^^]"; s; d
PRINT USING "[+#] [#-]"; s; d
f = 1.5: PRINT USING "[##.##]"; f
f = -2.25: PRINT USING "[##.##]"; f
f = 1.5: PRINT USING "[#.##^^^^]"; f
f = 12345.5: PRINT USING "[##.##^^^^^]"; f
f = 0.125: PRINT USING "[#.##]"; f
f = 0: f = -f: PRINT USING "[#.#]"; f
CONST c = 2.5
PRINT USING "[##]"; c
PRINT USING "[#.##^^^^]"; 2.5
PRINT USING "[#.##^^^^]"; 2.5#
PRINT USING "[#.##^^^^]"; 1 + 1
PRINT USING "[#.##^^^^]"; 7 \ 2
PRINT USING "[#.##^^^^]"; 2 ^ 3
PRINT USING "[#.##^^^^]"; s * 2
PRINT USING "[#.##^^^^]"; i + 1
PRINT USING "[#.##^^^^]"; LEN("abc")
PRINT USING "[#.##^^^^]"; 3 / 2
SYSTEM
