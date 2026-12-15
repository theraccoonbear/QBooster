' Probes out-of-range subscripts with TYPEs under ON ERROR: array elements of a TYPE and arrays of a TYPE read and store element 0 with error 9 (stores are not skipped); LBOUND/UBOUND of an element with a bad dimension
$CONSOLE:ONLY
Type Pt
    a As Integer
    s As String
    v(1 To 3) As Integer
    n(1 To 2) As String
End Type
Dim x As Pt, es(1 To 3) As Pt, one As Pt, i As Integer
On Error GoTo h
x.v(2) = 5
Print "r"; x.v(4)
x.v(0) = 7
Print x.v(1); x.v(2); x.v(3)
x.n(3) = "zz"
Print x.n(1); "|"; x.n(2)
i = 9
x.v(i) = 11
Print x.v(1)
Print UBound(x.v, 1); LBound(x.n, 1)
Print UBound(x.v, 2)
Print LBound(x.v, 0)
Print UBound(x.v, 1.6)
Print UBound(x.v, 1.4)
es(1).a = 1: es(1).s = "one"
es(9).a = 3
Print es(1).a; es(1).s
es(9).s = "nine"
Print es(1).a; es(1).s
es(0).v(2) = 22
Print es(1).v(2)
one = es(9)
Print "one"; one.a; one.s
es(2).a = 2: es(2).s = "two"
es(7) = es(2)
Print es(1).a; es(1).s
Print es(5).s
SYSTEM
h:
Print "err"; Err; _ErrorLine
Resume Next
