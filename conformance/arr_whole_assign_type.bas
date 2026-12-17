' Probes b() = a() between arrays of one TYPE (strings, member arrays, nested TYPEs): only the first element is copied, whatever the bounds
$CONSOLE:ONLY
TYPE Inner
    v AS LONG
    note AS STRING
END TYPE
TYPE T
    n AS LONG
    s AS STRING
    q(1 TO 2) AS INTEGER
    f AS STRING * 4
    kids(0 TO 1) AS Inner
END TYPE
DIM a(1 TO 3) AS T, b(-1 TO 1) AS T
a(1).n = 11: a(1).s = "one": a(1).q(2) = 12: a(1).f = "ff": a(1).kids(1).v = 13: a(1).kids(1).note = "kid"
a(2).n = 21: a(2).s = "two"
b() = a()
PRINT b(-1).n; b(-1).s; b(-1).q(2); "["; b(-1).f; "]"; b(-1).kids(1).v; b(-1).kids(1).note
PRINT b(0).n; "["; b(0).s; "]"
a(1).s = "changed": a(1).kids(1).note = "other"
PRINT b(-1).s; " "; b(-1).kids(1).note
DIM c(1, 1) AS T, d(2) AS T
c(0, 0).n = 5: c(1, 0).n = 6: c(0, 0).s = "grid"
d() = c()
PRINT d(0).n; d(1).n; d(0).s
TYPE P
    x AS INTEGER
    y AS INTEGER
END TYPE
DIM p1(2) AS P, p2(2) AS P
p1(0).x = 3: p1(0).y = 4: p1(1).x = 5
p2() = p1()
PRINT p2(0).x; p2(0).y; p2(1).x
SYSTEM
