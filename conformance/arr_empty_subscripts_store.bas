' Probes name() = value: a store into the first element in memory, converted as a store into an element
$CONSOLE:ONLY
DIM a(3) AS LONG
a() = 99
FOR i = 0 TO 3: PRINT a(i);: NEXT: PRINT
DIM d(1 TO 2, 3 TO 4) AS INTEGER
d() = 4.5
PRINT d(1, 3); d(2, 3); d(1, 4)
d() = 5.5
PRINT d(1, 3)
DIM s(1 TO 2) AS STRING
s() = "k"
PRINT "["; s(1); "]["; s(2); "]"
DIM f(1) AS STRING * 3
f() = "zzzz"
PRINT "["; f(0); "]"
f() = "y"
PRINT "["; f(0); "]"
a() = a() * 2 + 1
PRINT a(0)
DIM u(2) AS _UNSIGNED INTEGER
u() = -1
PRINT u(0)
SYSTEM
