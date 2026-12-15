' Probes ERASE: static arrays are zeroed, dynamic arrays are deallocated, several names in one statement, REDIM after ERASE
$CONSOLE:ONLY
Dim s(1 To 3) As Integer
Dim t(0 To 1) As String
Dim u(0 To 1, 0 To 1) As Double
ReDim d(1 To 4) As Long
ReDim e(0 To 2) As Single
ReDim f(0 To 1) As Integer
Dim i As Integer
For i = 1 To 3: s(i) = i: Next
t(0) = "a": t(1) = "b"
u(1, 1) = 2.5
d(4) = 9: e(2) = 1.5: f(1) = 3
Erase s
Print s(1); s(2); s(3); LBound(s); UBound(s)
Erase t, u
Print "["; t(0); t(1); "]"; u(1, 1); UBound(u, 2)
Erase d, e
ReDim d(1 To 2) As Long
Print UBound(d); d(1); d(2)
ReDim e(0 To 1) As Single
Print UBound(e); e(0); e(1)
Print f(1)
Erase f
ReDim f(0 To 3) As Integer
Print UBound(f); f(1)
Erase f
Erase f
Print "double erase ok"
SYSTEM
