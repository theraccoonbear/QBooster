' MKI$/MKL$/MKS$/MKD$ byte layouts: length and every byte via ASC, little-endian, IEEE for floats, special values.
$CONSOLE:ONLY
Dim v As Double, z As Double, n As Single

Sub Dump (s As String)
    Dim i As Integer
    Print Len(s);
    For i = 1 To Len(s)
        Print Asc(s, i);
    Next
    Print
End Sub

Print "MKI$"
Dump MKI$(0)
Dump MKI$(1)
Dump MKI$(-1)
Dump MKI$(256)
Dump MKI$(-2)
Dump MKI$(32767)
Dump MKI$(-32768)
Dump MKI$(&H1234)
Dump MKI$(70000)
Dump MKI$(3.7)
Dump MKI$(2.5)
Dump MKI$(-2.5)

Print "MKL$"
Dump MKL$(0)
Dump MKL$(1)
Dump MKL$(-1)
Dump MKL$(&H12345678)
Dump MKL$(2147483647)
Dump MKL$(&H80000000)
Dump MKL$(65536)
Dump MKL$(3.5)
Dump MKL$(2.5)

Print "MKS$"
Dump MKS$(0)
Dump MKS$(1)
Dump MKS$(1.5)
Dump MKS$(-0.1)
Dump MKS$(3.25)
Dump MKS$(1E-45)
Dump MKS$(3.4E38)
Dump MKS$(16777217)

Print "MKD$"
Dump MKD$(0)
Dump MKD$(1)
Dump MKD$(1.5)
Dump MKD$(-0.1)
Dump MKD$(3.14159265358979)
Dump MKD$(1E-310)
Dump MKD$(1.7976931348623157E308)

Print "specials"
z = 0
v = 1E308
v = v * 10
Dump MKD$(v)
Dump MKD$(-v)
Dump MKD$(v - v)
Dump MKD$(-z)
n = v
Dump MKS$(n)
Dump MKS$(-n)
Dump MKS$(-z)
n = v - v
Dump MKS$(n)
SYSTEM
