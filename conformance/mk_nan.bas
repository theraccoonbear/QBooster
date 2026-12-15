' The NaN from INF - INF: its MKD$/MKS$ bytes and PRINT text show the sign bit the CPU gives an invalid operation's result
' requires: x86-default-nan
$CONSOLE:ONLY
Dim v As Double, n As Single

Sub Dump (s As String)
    Dim i As Integer
    Print Len(s);
    For i = 1 To Len(s)
        Print Asc(s, i);
    Next
    Print
End Sub

v = 1E308
v = v * 10
Dump MKD$(v - v)
Dump MKD$(-(v - v))
n = v - v
Dump MKS$(n)
Dump MKS$(-n)
Print v - v; -(v - v)
Print n; -n
SYSTEM
