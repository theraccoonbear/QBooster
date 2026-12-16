' READ into array elements (numeric, unsigned, STRING, STRING * n, two dimensions, SUB-local and parameter arrays) and TYPE elements (numeric, STRING, STRING * n, nested, array elements, parameters); a subscript out of range (error 9) reads nothing
$CONSOLE:ONLY
TYPE Inner
    v AS _UNSIGNED INTEGER
    tag AS STRING * 2
END TYPE
TYPE Rec
    n AS INTEGER
    d AS DOUBLE
    t AS STRING
    f AS STRING * 4
    q(1 TO 3) AS LONG
    fs(0 TO 1) AS STRING * 3
    in AS Inner
END TYPE
DIM a(1 TO 3) AS INTEGER, u(2) AS _UNSIGNED _INTEGER64, s(2) AS STRING, fx(1) AS STRING * 3
DIM m(1, 2) AS SINGLE, r AS Rec, rs(1 TO 2) AS Rec, i AS INTEGER, j AS INTEGER, w AS STRING
ON ERROR GOTO bad

READ a(1), a(2), a(3)
PRINT a(1); a(2); a(3)
READ u(0), u(2), s(1), fx(0), fx(1)
PRINT u(0); u(2); "["; s(1); "]["; fx(0); "]["; fx(1); "]"; LEN(fx(1))
FOR i = 0 TO 1
    FOR j = 0 TO 2
        READ m(i, j)
    NEXT
NEXT
PRINT m(0, 0); m(0, 2); m(1, 0); m(1, 2)
DATA 1,2.5,3.5
DATA 18446744073709551615,&H10,"a, b",xy,toolong
DATA 0.5,1,2,3,4,5.25

READ r.n, r.d, r.t, r.f, r.q(2), r.fs(1), r.in.v, r.in.tag
PRINT r.n; r.d; "["; r.t; "]["; r.f; "]"; r.q(1); r.q(2); "["; r.fs(0); "]["; r.fs(1); "]"; r.in.v; "["; r.in.tag; "]"
READ rs(2).n, rs(2).f, rs(2).q(3), rs(2).in.tag
PRINT rs(1).n; rs(2).n; "["; rs(2).f; "]"; rs(2).q(3); "["; rs(2).in.tag; "]"
DATA 7.5,0.1,text,ab,-9,q,65535,xyz
DATA -3,abcdefg,2147483647,z

PRINT "SUB"
Fill a(), r
PRINT a(1); a(3); r.n; "["; r.f; "]"
Local
DATA 41,43,44,four,5,6

PRINT "out of range"
a(1) = 9
READ a(4)
READ w
PRINT a(1); w
READ s(3)
READ w
PRINT w
READ fx(2)
READ w
PRINT w; "["; fx(0); "]"
READ r.q(4)
READ w
PRINT w; r.q(1)
READ r.fs(2)
READ w
PRINT w; "["; r.fs(0); "]"
READ a(1), a(9), a(2)
READ w
PRINT a(1); a(2); w
DATA 100,200,300,400,500,1,2,3,600
PRINT "END"
SYSTEM

bad:
PRINT "error"; ERR
RESUME NEXT

SUB Fill (arr() AS INTEGER, p AS Rec)
    READ arr(1), arr(3), p.n, p.f
END SUB

SUB Local
    DIM la(2) AS LONG, lf(1) AS STRING * 2
    READ la(2), lf(1)
    PRINT la(2); "["; lf(1); "]"
END SUB
