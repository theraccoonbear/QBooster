' Probes b() = a() with STRING * n arrays: the first element is padded or truncated as a store into an element; to and from STRING arrays
$CONSOLE:ONLY
DIM f(1 TO 3) AS STRING * 3, g(3) AS STRING * 5
f(1) = "abcdef": f(2) = "q"
g() = f()
PRINT "["; g(0); "]["; g(1); "]"
g(0) = "longer": g(1) = "x"
f() = g()
PRINT "["; f(1); "]["; f(2); "]"
DIM s(2) AS STRING
s() = f()
PRINT "["; s(0); "]"; LEN(s(0))
s(0) = "variable"
f() = s()
PRINT "["; f(1); "]"
DIM h(1) AS STRING * 4
PRINT LEN(h(0)); ASC(h(0))
g() = h()
PRINT ASC(g(0)); ASC(g(0), 5)
SYSTEM
