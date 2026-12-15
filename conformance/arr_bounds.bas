' Probes static array bounds: default lower bound, 0 TO n, 1 TO n, negative bounds, 2 to 4 dimensions, LBOUND/UBOUND with a dimension argument
$CONSOLE:ONLY
Dim a(5) As Integer
Dim b(0 To 3) As Long
Dim c(1 To 4) As Single
Dim d(-3 To 2) As Double
Dim e(-2 To -1) As Integer
Dim f(0 To 1, 1 To 3) As Integer
Dim g(0 To 1, 1 To 2, -1 To 1) As Long
Dim h(0 To 1, 0 To 1, 0 To 1, 0 To 2) As Single
Print LBound(a); UBound(a)
Print LBound(b); UBound(b)
Print LBound(c); UBound(c)
Print LBound(d); UBound(d)
Print LBound(e); UBound(e)
Print LBound(f, 1); UBound(f, 1); LBound(f, 2); UBound(f, 2)
Print LBound(g, 1); UBound(g, 1); LBound(g, 2); UBound(g, 2); LBound(g, 3); UBound(g, 3)
Print LBound(h, 1); UBound(h, 1); LBound(h, 4); UBound(h, 4)
Print LBound(f); UBound(f)
d(-3) = 1.5: d(2) = 2.5
Print d(-3); d(2); d(0)
g(1, 2, -1) = 7: g(0, 1, 1) = 9
Print g(1, 2, -1); g(0, 1, 1); g(1, 1, 0)
h(1, 1, 1, 2) = 4.25
Print h(1, 1, 1, 2); h(0, 0, 0, 0)
Dim n As Integer
n = 3
Dim k(1 To n * 2) As Integer
Print UBound(k)
SYSTEM
