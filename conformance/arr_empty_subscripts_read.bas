' Probes name() read in an expression: the first element in memory, for any bounds and dimensions, in operators and builtin arguments
$CONSOLE:ONLY
DIM a(3) AS LONG
a(0) = 2: a(1) = 3
PRINT a()
PRINT a() * 3; a() + a(1); -a(); ABS(a()); STR$(a())
DIM c(2 TO 5) AS INTEGER
c(2) = 7: c(3) = 8
PRINT c()
DIM d(1 TO 2, 3 TO 4) AS DOUBLE
d(1, 3) = 1.5: d(2, 3) = 2.5
PRINT d()
DIM s(2) AS STRING
s(0) = "hi": s(1) = "no"
PRINT s(); LEFT$(s(), 1); s() + "!"; LEN(s(0))
DIM f(-2 TO 0) AS STRING * 3
f(-2) = "abc"
PRINT f(); f() = "abc"
IF a() = 2 THEN PRINT "two"
a(1) = a() + 10
PRINT a(1)
SYSTEM
