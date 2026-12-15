' Probes passing whole arrays name() to SUB and FUNCTION: 1-D, multi-dim, STRING, bounds seen by callee, writes visible to caller
$CONSOLE:ONLY
Dim a(1 To 4) As Integer
Dim m(0 To 1, 2 To 4) As Long
Dim s(-1 To 1) As String
Dim d(0 To 2) As Double
Dim i As Integer, j As Integer
For i = 1 To 4: a(i) = i * i: Next
Print SumA%(a())
Fill a()
Print a(1); a(2); a(3); a(4)
For i = 0 To 1: For j = 2 To 4: m(i, j) = i * 10 + j: Next: Next
Print Dims$(m())
Print Total&(m())
s(-1) = "p": s(0) = "q": s(1) = "r"
Print Join$(s())
Upcase s()
Print Join$(s())
d(0) = 1.5: d(2) = 2.25
Print Dsum#(d())
SYSTEM

Function SumA% (x() As Integer)
    Dim i As Integer, t As Integer
    For i = LBound(x) To UBound(x): t = t + x(i): Next
    SumA% = t
End Function

Sub Fill (x() As Integer)
    Dim i As Integer
    For i = LBound(x) To UBound(x): x(i) = -i: Next
End Sub

Function Dims$ (x() As Long)
    Dims$ = Str$(LBound(x, 1)) + Str$(UBound(x, 1)) + Str$(LBound(x, 2)) + Str$(UBound(x, 2))
End Function

Function Total& (x() As Long)
    Dim i As Integer, j As Integer, t As Long
    For i = LBound(x, 1) To UBound(x, 1)
        For j = LBound(x, 2) To UBound(x, 2): t = t + x(i, j): Next
    Next
    Total& = t
End Function

Function Join$ (x() As String)
    Dim i As Integer, r As String
    For i = LBound(x) To UBound(x): r = r + x(i): Next
    Join$ = r
End Function

Sub Upcase (x() As String)
    Dim i As Integer
    For i = LBound(x) To UBound(x): x(i) = UCase$(x(i)): Next
End Sub

Function Dsum# (x() As Double)
    Dim i As Integer, t As Double
    For i = LBound(x) To UBound(x): t = t + x(i): Next
    Dsum# = t
End Function
