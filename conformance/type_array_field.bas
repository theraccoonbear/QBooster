' Probes arrays inside TYPEs: 1-D array of nested TYPE, 2-D array field, array of strings field, UBOUND/LBOUND of array fields
$CONSOLE:ONLY
Type Coord
    x As Single
    y As Single
    z As Single
End Type
Type Poly
    count As Integer
    coords(1 To 8) As Coord
End Type
Type Mat
    m(0 To 3, 0 To 3) As Single
End Type
Type Names
    n(-1 To 1) As String
    v(2 To 4) As Integer
End Type
Dim p As Poly, q As Poly, mx As Mat, nm As Names
Dim i As Integer, j As Integer
Print p.count; p.coords(1).x; p.coords(8).z; mx.m(3, 3); "["; nm.n(0); "]"; nm.v(3)
Print LBound(p.coords); UBound(p.coords)
Print LBound(mx.m, 1); UBound(mx.m, 1); LBound(mx.m, 2); UBound(mx.m, 2)
Print LBound(nm.n); UBound(nm.n); LBound(nm.v); UBound(nm.v)
p.count = 2
For i = 1 To 8: p.coords(i).x = i: p.coords(i).y = i * 2: p.coords(i).z = -i: Next
For i = 0 To 3: For j = 0 To 3: mx.m(i, j) = i * 4 + j: Next: Next
nm.n(-1) = "lo": nm.n(1) = "hi": nm.v(2) = 20: nm.v(4) = 40
Print p.coords(3).x; p.coords(3).y; p.coords(3).z; p.coords(8).x
Print mx.m(0, 0); mx.m(1, 2); mx.m(3, 3)
Print nm.n(-1); nm.n(1); nm.v(2); nm.v(4)
q = p
p.coords(3).x = 99
Print q.coords(3).x; p.coords(3).x; q.count
SYSTEM
