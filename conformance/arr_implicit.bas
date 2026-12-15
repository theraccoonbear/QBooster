' Probes implicit arrays at module level: no DIM, bounds 0 TO 10 per dimension, type from the suffix else SINGLE, static (ERASE zeroes, REDIM raises error 10), created by LBOUND/UBOUND and by a whole-array argument
$CONSOLE:ONLY
On Error GoTo h
x(5) = 1.5
Print LBound(x); UBound(x); x(5); x(0)
y%(3) = 7
Print LBound(y%); UBound(y%); y%(3)
z(2, 3) = 4
Print LBound(z, 1); UBound(z, 1); LBound(z, 2); UBound(z, 2); z(2, 3)
Print w(4)
Print UBound(w)
t$(2) = "str"
Print t$(2); UBound(t$)
l&(1) = 4: d#(1) = 1.5: ll&&(1) = 9
Print l&(1); d#(1); ll&&(1)
a(1, 2, 3, 4) = 9
Print a(1, 2, 3, 4); UBound(a, 4)
b(1.6) = 5
Print UBound(b); b(2)
Print x(11)
Print "after"
Erase x
Print x(5); UBound(x)
ReDim x(1 To 3)
Print UBound(x)
Print UBound(q)
Print LBound(q, 1)
Foo zz()
Print UBound(zz)
Bar yy(3)
Print yy(3); UBound(yy)
Print ww%(2) + 1
Dim v As Long
v(3) = 4
Print v(3); v
Dim c(2) As Long
c(1) = 6
Print c(1); c(0)
SYSTEM
h:
Print "err"; Err
Resume Next

Sub Foo (arr() As Single)
    Print UBound(arr)
End Sub

Sub Bar (n As Single)
    n = n + 1
End Sub
