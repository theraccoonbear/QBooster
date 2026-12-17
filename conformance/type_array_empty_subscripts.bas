' Probes x().e: an element of the first TYPE value in memory of an array, read and stored, with array elements, nested TYPEs and after ERASE
$CONSOLE:ONLY
TYPE Inner
    v AS LONG
END TYPE
TYPE M
    n AS LONG
    s(2) AS STRING * 5
    q(1 TO 2, 0 TO 1) AS INTEGER
    t AS STRING
    k AS Inner
END TYPE
DIM x(1 TO 2) AS M
x(1).n = 10: x(2).n = 20
x(1).s(0) = "hello"
x(1).q(2, 1) = 7
x(1).t = "text"
x(1).k.v = 30
PRINT x().n; "["; x().s(0); "]"; x().q(2, 1); x().t; x().k.v
x().n = 11
x().s(1) = "ab"
x().k.v = x().k.v + 1
PRINT x(1).n; x(2).n; "["; x(1).s(1); "]"; x(1).k.v
ERASE x(1).s
PRINT x().s(0) = STRING$(5, 0)
x(1).s(0) = "hello"
ERASE x
PRINT x().s(0) = STRING$(5, 0); x().n
REDIM y(-1 TO 1) AS M
y(-1).t = "dynamic"
PRINT y().t
SYSTEM
