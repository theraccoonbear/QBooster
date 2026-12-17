' Probes b() = a() between numeric arrays of one type: name() is the first element in memory, so only it is copied, whatever the bounds or dimensions
$CONSOLE:ONLY
DIM a(3) AS LONG, b(3) AS LONG
FOR i = 0 TO 3: a(i) = i + 10: NEXT
b() = a()
FOR i = 0 TO 3: PRINT b(i);: NEXT: PRINT
DIM c(1 TO 3) AS INTEGER, d(-1 TO 1) AS INTEGER
c(1) = 7: c(2) = 8: c(3) = 9
d() = c()
PRINT d(-1); d(0); d(1)
DIM e(1 TO 2, 3 TO 4) AS DOUBLE, f(2, 2) AS DOUBLE
e(1, 3) = 1.5: e(2, 3) = 2.5: e(1, 4) = 3.5
f() = e()
PRINT f(0, 0); f(1, 0); f(0, 1)
DIM g(5) AS _UNSIGNED _BYTE, h(2 TO 3, 1 TO 2, 0 TO 1) AS _UNSIGNED _BYTE
g(0) = 250: g(1) = 1
h() = g()
PRINT h(2, 1, 0); h(3, 1, 0)
DIM q(2) AS _INTEGER64, r(1) AS _INTEGER64
q(0) = -9000000000000: q(1) = 1
r() = q()
PRINT r(0); r(1)
DIM s(2) AS SINGLE, t(2) AS SINGLE
s(0) = 1.25: s(2) = 3
t() = s()
PRINT t(0); t(2)
a() = a()
PRINT a(0); a(1)
SYSTEM
