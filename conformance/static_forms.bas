' Probes more STATIC forms: suffixed names without AS, several names in one STATIC, each numeric type, STATIC in a recursive FUNCTION, implicit variables and REDIM in a SUB ... STATIC
$CONSOLE:ONLY
Dim i As Integer
For i = 1 To 3
    Kinds
Next
Print Depth%(3); Depth%(2)
For i = 1 To 3
    Implicit
Next
For i = 1 To 3
    Grow i
Next
SYSTEM

Sub Kinds
    Static c%, t$, g!
    Static l As Long, q As _Integer64, d As Double, f As _Float
    c% = c% + 1: t$ = t$ + "k": g! = g! + 0.25
    l = l + 70000: q = q + 5000000000: d = d + 0.1: f = f + 0.5
    Print c%; t$; g!; l; q; d; f
End Sub

Function Depth% (n As Integer)
    Static calls As Integer
    calls = calls + 1
    If n > 0 Then
        Depth% = Depth%(n - 1)
    Else
        Depth% = calls
    End If
End Function

Sub Implicit Static
    cnt = cnt + 1
    name$ = name$ + "i"
    Print cnt; name$
End Sub

Sub Grow (n As Integer) Static
    Dim seen As Integer
    seen = seen + n
    ReDim buf(1 To n) As Integer
    buf(n) = seen
    Print UBound(buf); buf(n); seen
End Sub
