' Probes more array argument forms: a parameter array passed on, elements of a parameter array by reference, a string element in parentheses, suffix-named arrays, a 3-D parameter, an array and a scalar with the same name
$CONSOLE:ONLY
Dim a(1 To 3) As Integer
Dim c(0 To 1, 0 To 1, 0 To 2) As _Integer64
Dim s(1 To 2) As String
Dim names$(1 To 2), cnt%(0 To 1)
Dim x As Integer, x(2) As Integer
a(1) = 1: a(2) = 2: a(3) = 3
Outer a()
Print a(1); a(2); a(3)
c(1, 1, 2) = 12345678901234#
Print Cube&&(c()); UBound(c, 3)
s(1) = "ab"
Twice (s(1))
Print s(1)
Twice s(1)
Print s(1)
names$(1) = "n1": names$(2) = "n2": cnt%(1) = 4
Print Pick$(names$(), 2); CntOf%(cnt%())
x = 5: x(2) = 7
Print x; x(2); x + x(2)
SYSTEM

Sub Outer (p() As Integer)
    Inner p()
    BumpOne p(2)
    BumpOne (p(3))
End Sub

Sub Inner (q() As Integer)
    Dim i As Integer
    For i = LBound(q) To UBound(q): q(i) = q(i) * 10: Next
End Sub

Sub BumpOne (v As Integer)
    v = v + 1
End Sub

Sub Twice (t As String)
    t = t + t
End Sub

Function Cube&& (k() As _Integer64)
    Cube&& = k(1, 1, 2) + UBound(k, 1) + UBound(k, 2)
End Function

Function Pick$ (n$(), i As Integer)
    Pick$ = n$(i)
End Function

Function CntOf% (c%())
    CntOf% = c%(1) + UBound(c%)
End Function
