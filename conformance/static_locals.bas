' Probes STATIC locals persisting across calls, versus DIM locals re-initialised per call, and STATIC in a FUNCTION; separate statics per procedure
$CONSOLE:ONLY
Dim i As Integer
For i = 1 To 3
    Counter
Next
For i = 1 To 3
    Print Fn%; Fn2%
Next
SYSTEM

Sub Counter
    Static n As Integer
    Static s As String
    Static f As Single
    Dim d As Integer
    Dim t As String
    n = n + 1
    s = s + "x"
    f = f + 0.5
    d = d + 1
    t = t + "y"
    Print n; "["; s; "]"; f; d; "["; t; "]"
End Sub

Function Fn%
    Static c As Integer
    c = c + 1
    Fn% = c
End Function

Function Fn2%
    Static c As Integer
    c = c + 10
    Fn2% = c
End Function
