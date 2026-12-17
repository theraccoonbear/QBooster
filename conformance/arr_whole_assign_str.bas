' Probes b() = a() between STRING arrays: only the first element in memory is copied
$CONSOLE:ONLY
DIM a(2) AS STRING, b(2) AS STRING
a(0) = "x": a(1) = "y": a(2) = "z"
b() = a()
PRINT "["; b(0); "]["; b(1); "]["; b(2); "]"
a(0) = "changed"
PRINT "["; b(0); "]"
DIM c$(1 TO 2), d$(-3 TO -1)
c$(1) = "first": c$(2) = "second"
d$() = c$()
PRINT "["; d$(-3); "]["; d$(-2); "]"
DIM e(1, 1) AS STRING, f(3) AS STRING
e(0, 0) = "corner": e(1, 0) = "next"
f() = e()
PRINT "["; f(0); "]["; f(1); "]"
b() = b()
PRINT "["; b(0); "]"
SYSTEM
