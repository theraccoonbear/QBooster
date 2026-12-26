' _MK$(_BIT, value) and _MK$(_UNSIGNED _BIT, value): one byte holding the low bit
$CONSOLE:ONLY
Dim b1 As _Bit, ub1 As _Unsigned _Bit, v As Long, d As Double

Sub Dump (s As String)
    Dim i As Integer
    Print Len(s);
    For i = 1 To Len(s)
        Print Asc(s, i);
    Next
    Print
End Sub

Print "_BIT"
Dump _MK$(_BIT, 0)
Dump _MK$(_BIT, 1)
Dump _MK$(_BIT, -1)
Dump _MK$(_BIT, 2)
Dump _MK$(_BIT, 3)
Dump _MK$(_BIT, 255)
Dump _MK$(_BIT, 2.5)
Dump _MK$(_BIT, 3.5)
Dump _MK$(_BIT, -0.5)
Print "_UNSIGNED _BIT"
Dump _MK$(_UNSIGNED _BIT, 0)
Dump _MK$(_UNSIGNED _BIT, 1)
Dump _MK$(_UNSIGNED _BIT, -1)
Dump _MK$(_UNSIGNED _BIT, 2)
Dump _MK$(_UNSIGNED _BIT, 3)
Dump _MK$(_UNSIGNED _BIT, 255)
Dump _MK$(_UNSIGNED _BIT, 2.5)
Dump _MK$(_UNSIGNED _BIT, 3.5)
Print "variables"
b1 = -1: ub1 = 1: v = 1001: d = 6.5
Dump _MK$(_BIT, b1)
Dump _MK$(_UNSIGNED _BIT, ub1)
Dump _MK$(_BIT, v)
Dump _MK$(_UNSIGNED _BIT, v)
Dump _MK$(_BIT, d)
Dump _MK$(_UNSIGNED _BIT, d)
SYSTEM
