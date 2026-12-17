' Probes ERASE of an array element of a TYPE reached through a variable, an array element, nested elements, a SUB parameter, a SUB local, SHARED, mixed with plain arrays
$CONSOLE:ONLY
TYPE Cell
    d(-2 TO 1, 1 TO 3) AS INTEGER
    tag AS STRING
END TYPE
TYPE Row
    c(0 TO 2) AS Cell
    w(1 TO 3) AS LONG
END TYPE
DIM SHARED g AS Row
DIM r(1 TO 3) AS Row
DIM plain(3) AS LONG
DIM i AS LONG, j AS LONG
FOR i = 1 TO 3
    r(i).w(1) = i * 10: r(i).w(3) = i * 30
    r(i).c(1).d(-2, 1) = i: r(i).c(1).d(1, 3) = -i: r(i).c(1).tag = "t" + STR$(i)
    r(i).c(2).d(0, 2) = i * 100
NEXT
plain(2) = 42
ERASE r(2).w
PRINT r(1).w(1); r(2).w(1); r(2).w(3); r(3).w(3); r(2).c(1).d(-2, 1)
ERASE r(3).c(1).d
PRINT r(3).c(1).d(-2, 1); r(3).c(1).d(1, 3); r(3).c(1).tag; r(3).c(2).d(0, 2); r(1).c(1).d(1, 3)
i = 1
ERASE r(i).c, plain
PRINT r(1).c(1).d(-2, 1); "["; r(1).c(1).tag; "]"; r(1).c(2).d(0, 2); r(1).w(3); plain(2); r(2).c(1).tag
ERASE r ( 2 ) . c ( 1 ) . d
PRINT r(2).c(1).d(-2, 1); r(2).c(1).d(1, 3); r(2).c(2).d(0, 2)
g.w(2) = 5: g.c(0).d(0, 1) = 6
ClearShared
PRINT g.w(2); g.c(0).d(0, 1)
r(3).w(2) = 7: r(3).c(2).tag = "kept"
ClearParam r(3)
PRINT r(3).w(2); r(3).c(2).d(0, 2); r(3).c(2).tag
Local
Local
SYSTEM

SUB ClearShared
    ERASE g.w
    PRINT "shared"; g.w(2); g.c(0).d(0, 1)
    ERASE g.c
END SUB

SUB ClearParam (v AS Row)
    ERASE v.w
    ERASE v.c(2).d
END SUB

SUB Local
    DIM v AS Row
    PRINT "local"; v.w(1); v.c(0).d(0, 1)
    v.w(1) = 3: v.c(0).d(0, 1) = 4
    ERASE v.c(0).d
    PRINT v.w(1); v.c(0).d(0, 1)
END SUB
