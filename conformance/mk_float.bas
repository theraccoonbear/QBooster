' _MK$(_FLOAT, value): the 10-byte x87 extended layout then zeros, for literals, a _FLOAT variable and an _INTEGER64 converted to _FLOAT
' requires: x87-long-double
$CONSOLE:ONLY
Dim q As _Integer64, f As _Float

Sub Dump (s As String)
    Dim i As Integer
    Print Len(s);
    For i = 1 To Len(s)
        Print Asc(s, i);
    Next
    Print
End Sub

Dump _MK$(_FLOAT, 1)
Dump _MK$(_FLOAT, -1.5)
Dump _MK$(_FLOAT, 0.1)
Dump _MK$(_FLOAT, 3.14159265358979323846##)
q = -5000000000: f = 1.25
Dump _MK$(_FLOAT, f)
Dump _MK$(_FLOAT, q)
SYSTEM
