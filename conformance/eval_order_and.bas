' AND with a comparison that calls nothing on its right evaluates that comparison first (issue #129, SSS backdrop_test 3.07)
$CONSOLE:ONLY
' qb64pe writes "a AND (b = c)" as "a & -(b == c)". g++ (x86-64, -O0, as
' qb64pe 4.5.0 builds; seen with GCC 16) folds "x & -(cmp)" into "cmp * x"
' when the comparison has no function call, so the comparison is evaluated
' before the left operand. A comparison that calls anything (a FUNCTION, ABS,
' INT of a float, an array element: array_check) is not folded and the
' operands go left to right; so are OR and XOR. Another C++ compiler, or
' another GCC version, could give different output here
' (docs/adr/1129-operand-evaluation-order.md).
TYPE PT
    x AS INTEGER
END TYPE
DIM SHARED tr AS STRING
DIM v AS SINGLE, w AS SINGLE, i AS INTEGER, fv AS SINGLE, s AS STRING
DIM p AS PT, q(3) AS PT, a(3) AS INTEGER, fs AS STRING * 3

v = 1: PRINT "1 "; F(v) <> 0 AND v = 5
v = 1: PRINT "2 "; F(v) <> 0 AND ABS(v - 5) < .001
v = 1: PRINT "3 "; F(v) <> 0 AND ABS(v - 5) < .001 AND F(w) = -1 AND v = 5
v = 1: PRINT "4 "; F(v) <> 0 AND F(w) = -1 AND v = 5
v = 1: PRINT "5 "; F(v) <> 0 AND v = 5 AND F(w) = -1
v = 1: PRINT "6 "; v = 1 AND F(v) <> 0
v = 1: PRINT "7 "; (F(v) <> 0 AND v = 5) OR v = 5
v = 1: PRINT "8 "; F(v) <> 0 AND (v = 5 AND v > 0)
v = 1: PRINT "9 "; F(v) <> 0 OR v = 5
v = 1: PRINT "10 "; F(v) <> 0 XOR v = 5
v = 1: PRINT "11 "; F(v) AND v = 5
v = 1: PRINT "12 "; F(v) AND NOT (v = 5)
v = 1: w = 5: PRINT "13 "; F(v) AND v = w
v = 1: PRINT "14 "; F(v) AND v + 1 = 6
v = 1: PRINT "15 "; F(v) AND -v = -5
v = 1: PRINT "16 "; F(v) AND v \ 1 = 5
v = 1: PRINT "17 "; F(v) AND v MOD 3 = 2
v = 1: PRINT "18 "; F(v) AND v ^ 1 = 5
v = 1: PRINT "19 "; F(v) AND INT(v) = 5
v = 1: IF F(v) <> 0 AND v = 5 THEN PRINT "20 then" ELSE PRINT "20 else"
v = 1: IF F(v) <> 0 AND ABS(v - 5) < .001 THEN PRINT "21 then" ELSE PRINT "21 else"
i = 1: PRINT "22 "; GI(i) AND (i = 11); (GI(i) = 21) AND (i = 21)
i = 1: PRINT "23 "; GI(i) AND ABS(i) = 11
i = 1: PRINT "24 "; GI(i) AND INT(i) = 11
i = 1: PRINT "25 "; GI(i) AND FIX(i) = 11; GI(i) AND CINT(i) = 21; GI(i) AND CLNG(i) = 31
i = 1: PRINT "26 "; GI(i) AND CSNG(i) = 11; GI(i) AND CDBL(i) = 21
i = 1: PRINT "27 "; GI(i) AND SGN(i - 5) = 1
i = 1: PRINT "28 "; GI(i) AND LEN(fs) = 3; GI(i) AND LEN(i) = 2
fv = 1: PRINT "29 "; GI(i) AND fv MOD 1 = 0
s = "ab": PRINT "30 "; GS(s) AND LEN(s) = 3
s = "ab": PRINT "31 "; GS(s) AND s = "abz"
p.x = 1: PRINT "32 "; GI(p.x) AND p.x = 11
q(1).x = 1: PRINT "33 "; GI(q(1).x) AND q(1).x = 11
a(1) = 1: PRINT "34 "; GI(a(1)) AND a(1) = 11
i = 1: PRINT "35 "; GI(i) AND (NOT i) = -12; GI(i) AND -i = -21; GI(i) AND i + 0 = 31
tr = "": i = T(1) = 1 AND T(2) = 2: PRINT "36 "; tr
tr = "": i = T(1) AND T(2) = 2: PRINT "37 "; tr
tr = "": i = T(1) = 1 AND T(2): PRINT "38 "; tr
SYSTEM

FUNCTION F% (x AS SINGLE)
    x = 5
    F% = -1
END FUNCTION

FUNCTION GI% (x AS INTEGER)
    x = x + 10
    GI% = x
END FUNCTION

FUNCTION GS% (x AS STRING)
    x = x + "z"
    GS% = 1
END FUNCTION

FUNCTION T% (n AS INTEGER)
    tr = tr + LTRIM$(STR$(n))
    T% = n
END FUNCTION
