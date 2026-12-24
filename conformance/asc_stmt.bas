' ASC statement: ASC(s$, pos) = code and ASC(s$) = code on variables, array elements, TYPE fields and STRING * n; codes outside 0 to 255, float codes and positions, errors trapped with ON ERROR
$CONSOLE:ONLY
TYPE R
    n AS LONG
    s AS STRING
    f AS STRING * 4
END TYPE
DIM SHARED k AS LONG
DIM s AS STRING, t$, fx AS STRING * 5, d AS DOUBLE, sg AS SINGLE
DIM a(1 TO 3) AS STRING, af(2) AS STRING * 3, r AS R, ra(1) AS R
ON ERROR GOTO h

s = "a/b"
k = 2
ASC(s, k) = 92
PRINT s
ASC(s, 1) = 65
ASC(s, 3) = 66
PRINT s
ASC(s) = 97
PRINT s
ASC(s, k + 1) = ASC("z")
PRINT s
ASC(s, 2) = ASC(s, 1) + 1
PRINT s

PRINT "codes"
s = "abcdefg"
ASC(s, 1) = 0
ASC(s, 2) = 255
ASC(s, 3) = 256
ASC(s, 4) = 300
ASC(s, 5) = -1
ASC(s, 6) = -256
ASC(s, 7) = 65 + 65536
PRINT ASC(s, 1); ASC(s, 2); ASC(s, 3); ASC(s, 4); ASC(s, 5); ASC(s, 6); ASC(s, 7); LEN(s)

PRINT "float codes and positions"
s = "abcdefg"
d = 66.5: ASC(s, 1) = d
d = 67.5: ASC(s, 2) = d
d = 68.49: ASC(s, 3) = d
sg = 69.6: ASC(s, 4) = sg
ASC(s, 5) = 70.5
ASC(s, 6) = 71.5
d = 1.5: ASC(s, d) = 120
PRINT s
d = 2.5: ASC(s, d) = 121
PRINT s
d = 6.5: ASC(s, d) = 122
PRINT s
ASC(s, 2.4) = 49
PRINT s
ASC(s, 3.6) = 50
PRINT s

PRINT "positions out of range"
s = "abc"
ASC(s, 0) = 65: PRINT s
ASC(s, 4) = 65: PRINT s
ASC(s, -1) = 65: PRINT s
ASC(s, 32768) = 65: PRINT s
ASC(s, 2147483647) = 65: PRINT s
ASC(s, 3) = 67: PRINT s

PRINT "empty string"
t$ = ""
ASC(t$) = 65: PRINT LEN(t$)
ASC(t$, 1) = 65: PRINT LEN(t$)
ASC(t$, 0) = 65: PRINT LEN(t$)

PRINT "unset string"
DIM u AS STRING
ASC(u, 1) = 66
ASC(u) = 66
PRINT LEN(u)

PRINT "STRING * n"
fx = "hello"
ASC(fx, 1) = 72
ASC(fx, 5) = 79
PRINT fx
ASC(fx) = 74
PRINT fx
ASC(fx, 6) = 33
PRINT fx; LEN(fx)
fx = "hi"
PRINT "["; fx; "]"
ASC(fx, 4) = 88
PRINT "["; fx; "]"

PRINT "array elements"
a(1) = "one": a(2) = "two": a(3) = ""
k = 2
ASC(a(k), 1) = 84
ASC(a(1), k) = 78
ASC(a(3), 1) = 65
PRINT a(1); a(2); LEN(a(3))
ASC(a(k + 1)) = 66
PRINT LEN(a(3))
af(0) = "xyz": af(2) = "abc"
ASC(af(2), 2) = 66
ASC(af(0)) = 88
PRINT af(0); af(1); af(2)
ASC(a(0), 1) = 65
PRINT "after bad element"
ASC(a(4), 1) = 65
PRINT "after bad element 2"

PRINT "TYPE elements"
r.s = "hello": r.f = "world"
ASC(r.s, 1) = 72
ASC(r.f, 5) = 68
ASC(r.f) = 87
PRINT r.s; r.f
ra(1).s = "xx": ra(1).f = "yyyy"
k = 1
ASC(ra(k).s, 2) = 89
ASC(ra(k).f, 4) = 90
PRINT ra(1).s; ra(1).f
ASC(ra(2).s) = 1
PRINT "after bad TYPE element"

PRINT "evaluation"
s = "abc"
k = 1
ASC(s, k) = bump(1)
PRINT s; k
ASC(s, bump(2)) = bump(3)
PRINT s; k
s = "abc"
ASC(s, 9) = bump(9)
PRINT s; k
SYSTEM

FUNCTION bump& (v AS LONG)
    k = k + 1
    bump& = 64 + v
END FUNCTION

h:
PRINT "err"; ERR
RESUME NEXT
