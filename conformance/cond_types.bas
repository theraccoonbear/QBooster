' Conditions of every numeric type in IF, ELSEIF, WHILE, DO WHILE/UNTIL and LOOP WHILE/UNTIL: nonzero is true, including NaN, fractions and the top bit of 64-bit values; -0 is false
$CONSOLE:ONLY
DIM b AS _BYTE, ub AS _UNSIGNED _BYTE, i AS INTEGER, ui AS _UNSIGNED INTEGER
DIM l AS LONG, ul AS _UNSIGNED LONG, q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64
DIM s AS SINGLE, d AS DOUBLE, f AS _FLOAT, big AS DOUBLE, nan AS DOUBLE, n AS INTEGER

b = -128: ub = 128: i = -32768: ui = 32768: l = -2147483648: ul = 2147483648
q = _SHL(1, 62): uq = _SHL(1, 63)
IF b THEN PRINT "b";
IF ub THEN PRINT " ub";
IF i THEN PRINT " i";
IF ui THEN PRINT " ui";
IF l THEN PRINT " l";
IF ul THEN PRINT " ul";
IF q THEN PRINT " q";
IF uq THEN PRINT " uq";
IF uq + uq THEN PRINT " uq+uq" ELSE PRINT " not uq+uq";
IF ul + ul THEN PRINT " ul+ul" ELSE PRINT " not ul+ul";
PRINT

s = .25: d = .001: f = 1E-30
IF s THEN PRINT "s";
IF d THEN PRINT " d";
IF f THEN PRINT " f";
IF s - .25 THEN PRINT " s-.25" ELSE PRINT " not s-.25";
IF .5 THEN PRINT " .5";
IF 1 / 3 THEN PRINT " 1/3";
PRINT

big = 1E+300: big = big * big: nan = big - big
IF nan THEN PRINT "nan";
IF big THEN PRINT " big";
d = 0: d = -d
IF d THEN PRINT " -0" ELSE PRINT " not -0";
s = 1E-30: s = s * s
IF s THEN PRINT " tiny" ELSE PRINT " not tiny";
PRINT

d = 0
IF d THEN
    PRINT "if"
ELSEIF s + .5 THEN
    PRINT "elseif .5"
ELSE
    PRINT "else"
END IF

d = 2.5: n = 0
WHILE d
    d = d - .5: n = n + 1
WEND
PRINT "while"; n; d

ub = 3: n = 0
DO WHILE ub
    ub = ub - 1: n = n + 1
LOOP
PRINT "do while"; n

uq = 3: n = 0
DO UNTIL uq = 0
    uq = uq - 1: n = n + 1
LOOP
PRINT "do until"; n

s = 1.5: n = 0
DO
    s = s - .5: n = n + 1
LOOP WHILE s
PRINT "loop while"; n; s

f = .75: n = 0
DO
    f = f - .25: n = n + 1
LOOP UNTIL NOT f
PRINT "loop until not"; n

q = -1: n = 0
DO
    q = q + 1: n = n + 1
LOOP UNTIL q
PRINT "loop until"; n
SYSTEM
