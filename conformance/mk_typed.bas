' _MK$(type, value) for INTEGER, LONG, _INTEGER64, SINGLE, DOUBLE and _FLOAT: length and every byte via ASC; float arguments to integer types round to even, wide integers wrap.
$CONSOLE:ONLY
Dim i As Integer, l As Long, q As _Integer64, s As Single, d As Double, f As _Float

Sub Dump (s As String)
    Dim i As Integer
    Print Len(s);
    For i = 1 To Len(s)
        Print Asc(s, i);
    Next
    Print
End Sub

Print "INTEGER"
Dump _MK$(INTEGER, 0)
Dump _MK$(INTEGER, -2)
Dump _MK$(INTEGER, &H1234)
Dump _MK$(INTEGER, 70000)
Dump _MK$(INTEGER, 3.5)
Dump _MK$(INTEGER, 2.5)
Dump _MK$(INTEGER, -2.5)
Print "LONG"
Dump _MK$(LONG, 0)
Dump _MK$(LONG, -1)
Dump _MK$(LONG, &H12345678)
Dump _MK$(LONG, 2147483647)
Dump _MK$(LONG, 3.5)
Dump _MK$(LONG, 2.5)
Print "_INTEGER64"
Dump _MK$(_INTEGER64, 0)
Dump _MK$(_INTEGER64, -1)
Dump _MK$(_INTEGER64, &H123456789ABCDEF0&&)
Dump _MK$(_INTEGER64, 9223372036854775807)
Dump _MK$(_INTEGER64, -9223372036854775807)
Dump _MK$(_INTEGER64, 1.5)
Dump _MK$(_INTEGER64, 2.5)
Dump _MK$(_INTEGER64, 4294967296)
Print "SINGLE"
Dump _MK$(SINGLE, 0)
Dump _MK$(SINGLE, 1.5)
Dump _MK$(SINGLE, -0.1)
Dump _MK$(SINGLE, 16777217)
Dump _MK$(SINGLE, 3.4E38)
Print "DOUBLE"
Dump _MK$(DOUBLE, 0)
Dump _MK$(DOUBLE, 1.5)
Dump _MK$(DOUBLE, -0.1)
Dump _MK$(DOUBLE, 3.14159265358979)
Dump _MK$(DOUBLE, 1.7976931348623157E308)
Print "_FLOAT"
Dump _MK$(_FLOAT, 0)
Dump _MK$(_FLOAT, 1)
Dump _MK$(_FLOAT, -1.5)
Dump _MK$(_FLOAT, 0.1)
Dump _MK$(_FLOAT, 3.14159265358979323846##)
Print "variables"
i = -300: l = 100000: q = -5000000000: s = 0.5: d = -2.25: f = 1.25
Dump _MK$(INTEGER, i)
Dump _MK$(LONG, l)
Dump _MK$(_INTEGER64, q)
Dump _MK$(SINGLE, s)
Dump _MK$(DOUBLE, d)
Dump _MK$(_FLOAT, f)
Print "conversions between types"
Dump _MK$(LONG, i)
Dump _MK$(_INTEGER64, l)
Dump _MK$(DOUBLE, s)
Dump _MK$(SINGLE, d)
Dump _MK$(INTEGER, d)
Dump _MK$(_FLOAT, q)
Print "same bytes as the plain functions"
Print _MK$(INTEGER, 1234) = MKI$(1234); _MK$(LONG, 123456) = MKL$(123456); _MK$(SINGLE, 1.5) = MKS$(1.5); _MK$(DOUBLE, 1.5) = MKD$(1.5)
SYSTEM
