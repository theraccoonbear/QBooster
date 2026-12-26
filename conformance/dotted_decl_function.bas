' a FUNCTION line in an unnamed DECLARE LIBRARY block does not open a procedure: a later DIM SHARED TYPE variable is still shared, and a plain dotted name is still one name (#634)
$CONSOLE:ONLY
DECLARE LIBRARY
    FUNCTION getpid& ()
END DECLARE
TYPE t
    cn AS STRING * 8
    n AS LONG
END TYPE
DIM SHARED id AS t
DIM SHARED arr(2) AS t
DIM plain AS t
id.cn = "abc"
id.n = 7
arr(1).cn = "xyz"
a.b = 5
PRINT getpid& > 0
show
SYSTEM
SUB show
    d$ = id.cn
    PRINT d$; id.n; arr(1).cn
    PRINT a.b
    a.b = 6
    PRINT a.b
    PRINT plain.n
END SUB
