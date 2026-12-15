' Probes STATIC fixed-length strings: kept across calls in a SUB and in SUB ... STATIC, starting as NULs
$CONSOLE:ONLY
Dim i As Integer
For i = 1 To 3
    Keep i
    KeepAll i
Next
SYSTEM

Sub Keep (n As Integer)
    Static s As String * 4
    Print "["; s; "]"; Asc(s, 1); Len(s)
    s = Chr$(64 + n) + Left$(s, 3)
End Sub

Sub KeepAll (n As Integer) Static
    Dim t As String * 3
    Print "["; t; "]";
    t = Chr$(96 + n) + t
    Print "["; t; "]"
End Sub
