' Probes b() = a() between static and dynamic (REDIM) arrays, and from an erased dynamic array, which reads as zero
$CONSOLE:ONLY
DIM a(3) AS LONG
REDIM b(1 TO 4) AS LONG
a(0) = 7: a(1) = 8
b() = a()
PRINT b(1); b(2)
b(1) = 70
a() = b()
PRINT a(0); a(1)
n = 2
DIM c(n) AS LONG
c() = a()
PRINT c(0)
REDIM e(5) AS LONG
e(0) = 9
ERASE e
c() = e()
PRINT c(0)
TYPE T
    v AS LONG
    s AS STRING
END TYPE
REDIM t1(2) AS T
DIM t2(2) AS T
t1(0).v = 4: t1(0).s = "dyn"
t2() = t1()
PRINT t2(0).v; t2(0).s
REDIM _PRESERVE t1(5) AS T
t1(0).v = 40
t2() = t1()
PRINT t2(0).v; t2(0).s
SYSTEM
