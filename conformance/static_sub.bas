' Probes SUB ... STATIC and FUNCTION ... STATIC: every local persists across calls, including arrays and strings
$CONSOLE:ONLY
Dim i As Integer
For i = 1 To 3
    Tally
Next
For i = 1 To 3
    Print Acc%(i)
Next
Print Mixed
Print Mixed
SYSTEM

Sub Tally Static
    Dim n As Integer
    Dim s As String
    Dim a(1 To 3) As Integer
    n = n + 1
    s = s + "ab"
    a(n) = n * 10
    Print n; s; a(1); a(2); a(3)
End Sub

Function Acc% (x As Integer) Static
    Dim total As Integer
    total = total + x
    Acc% = total
End Function

Function Mixed% Static
    Dim k As Integer
    Static j As Integer
    k = k + 1
    j = j + 2
    Mixed% = k * 100 + j
End Function
