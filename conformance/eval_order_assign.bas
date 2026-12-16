' Assignments whose target subscript and value both call FUNCTIONs: which is evaluated first (issue #129)
$CONSOLE:ONLY
' An array element: qb64pe computes the offset in a statement of its own
' (tmp_long = array_check(...)), then the value. An element of a TYPE: qb64pe
' writes "element = value", which C++17 sequences value first, or
' qbs_set(element, value) for a string, whose arguments g++ (x86-64, -O0, as
' qb64pe 4.5.0 builds) evaluates right to left. The string forms could differ
' under another C++ compiler (docs/adr/1129-operand-evaluation-order.md).
TYPE PT
    x AS INTEGER
    s AS STRING
END TYPE
DIM SHARED tr AS STRING
DIM i AS INTEGER, a(40) AS INTEGER, sa(5) AS STRING, q(40) AS PT, p AS PT

tr = "": a(T(1)) = T(2): PRINT "1 "; tr
tr = "": sa(T(1)) = TS(2): PRINT "2 "; tr
tr = "": q(T(1)).x = T(2): PRINT "3 "; tr
tr = "": q(T(1)).s = TS(2): PRINT "4 "; tr
tr = "": p.x = T(1) + T(2): PRINT "6 "; tr
tr = "": a(T(1) + T(2)) = T(3) * T(4): PRINT "7 "; tr

i = 1: a(i) = GI(i): PRINT "8 "; a(1); a(11)
i = 1: q(i).x = GI(i): PRINT "9 "; q(1).x; q(11).x
i = 1: q(i).s = STR$(GI(i)): PRINT "10 "; q(1).s; "|"; q(11).s
i = 1: sa(i) = STR$(GI(i)): PRINT "11 "; sa(1)
i = 1: a(GI(i)) = i: PRINT "12 "; a(11)
i = 1: q(GI(i)).x = i: PRINT "13 "; q(11).x
SYSTEM

FUNCTION T% (n AS INTEGER)
    tr = tr + LTRIM$(STR$(n))
    T% = n
END FUNCTION

FUNCTION TS$ (n AS INTEGER)
    tr = tr + LTRIM$(STR$(n))
    TS$ = CHR$(64 + n)
END FUNCTION

FUNCTION GI% (x AS INTEGER)
    x = x + 10
    GI% = x
END FUNCTION
