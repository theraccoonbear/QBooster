' AS type element-list arrays in a TYPE under OPTION BASE 1: a bound without TO starts at 1, an explicit one is kept
$CONSOLE:ONLY
OPTION BASE 1
TYPE grid
    AS LONG a(3), b(2, 2), c
    AS LONG d(0 TO 2), e(-1 TO 1, 2)
END TYPE
DIM g AS grid
g.a(1) = 1: g.a(3) = 3: g.b(2, 2) = 4: g.b(1, 1) = 5: g.c = 6
g.d(0) = 7: g.d(2) = 8: g.e(-1, 1) = 9: g.e(1, 2) = 10
PRINT g.a(1); g.a(3); g.b(2, 2); g.b(1, 1); g.c; g.d(0); g.d(2); g.e(-1, 1); g.e(1, 2)
SYSTEM
