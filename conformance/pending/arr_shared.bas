' Probes DIM SHARED arrays visible inside SUB and FUNCTION without being passed, and non-shared arrays not leaking
$CONSOLE:ONLY
Dim Shared gs(1 To 3) As Integer
Dim Shared gt(0 To 1, 0 To 1) As String
Dim lc(1 To 3) As Integer
Dim i As Integer
For i = 1 To 3: gs(i) = i * 10: lc(i) = i * 100: Next
gt(1, 0) = "x": gt(0, 1) = "y"
Bump
Print gs(1); gs(2); gs(3)
Print SumG%
Print gt(1, 0); gt(0, 1); "["; gt(0, 0); "]"
Print lc(1); lc(3)
SYSTEM

Sub Bump
    Dim i As Integer
    For i = LBound(gs) To UBound(gs): gs(i) = gs(i) + 1: Next
    gt(0, 0) = "z"
    Print UBound(gt, 1); UBound(gt, 2)
End Sub

Function SumG%
    Dim i As Integer, s As Integer
    For i = 1 To 3: s = s + gs(i): Next
    SumG% = s
End Function
