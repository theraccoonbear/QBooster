' Probes STATIC arrays and STATIC TYPE variables in procedures: contents persist across calls
$CONSOLE:ONLY
Type Pt
    x As Integer
    y As Integer
End Type
Dim i As Integer
For i = 1 To 3
    Push i * 11
Next
Walk
Walk
SYSTEM

Sub Push (v As Integer)
    Static stk(1 To 3) As Integer
    Static n As Integer
    n = n + 1
    stk(n) = v
    Print n; stk(1); stk(2); stk(3)
End Sub

Sub Walk
    Static p As Pt
    Static names(0 To 1) As String
    p.x = p.x + 1
    p.y = p.y + 2
    names(p.x - 1) = "w" + LTrim$(Str$(p.x))
    Print p.x; p.y; "["; names(0); "]"; "["; names(1); "]"
End Sub
