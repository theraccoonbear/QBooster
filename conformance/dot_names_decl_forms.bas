' Each way of declaring a TYPE variable makes A.B an element: AS lists, REDIM, STATIC, array parameters, SHARED AS, in an IF, a _MEM variable
$CONSOLE:ONLY
TYPE pt
    x AS LONG
    y AS LONG
END TYPE
DIM AS pt a1, a2
DIM b1 AS pt, b2 AS pt
DIM c1(1 TO 3) AS pt
REDIM r1(2) AS pt
DIM SHARED AS pt s1, s2
DIM AS LONG pl, pm
a1.x = 1: a2.y = 2
b1.x = 3: b2.y = 4
c1(2).x = 5
r1(1).y = 6
s1.x = 7
pl.q = 8
pm.q = 9
IF pl.q > 0 THEN DIM d1 AS pt: d1.x = 10: PRINT d1.x
PRINT a1.x; a2.y; b1.x; b2.y; c1(2).x; r1(1).y; s1.x; pl.q; pm.q
Sums c1()
Stat
Stat
Gl
DIM m AS _MEM
m = _MEMNEW(16)
PRINT m.SIZE
_MEMFREE m
SYSTEM

SUB Sums (arr() AS pt)
    arr(2).x = arr(2).x + 100
    PRINT arr(2).x
END SUB

SUB Stat
    STATIC st AS pt
    st.x = st.x + 1
    PRINT st.x
END SUB

SUB Gl
    SHARED s2 AS pt
    s2.y = 42
    PRINT s2.y; s1.x
END SUB
