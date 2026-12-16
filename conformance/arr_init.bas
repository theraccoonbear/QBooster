' Probes default initialisation of arrays of each element type: numeric zero, empty STRING
$CONSOLE:ONLY
Dim ai(0 To 2) As Integer
Dim al(0 To 2) As Long
Dim aq(0 To 2) As _Integer64
Dim as1(0 To 2) As Single
Dim ad(0 To 2) As Double
Dim au(0 To 2) As _Unsigned Long
Dim ab(0 To 2) As _Byte
Dim ass(0 To 2) As String
Dim ax(0 To 2) As String * 4
Dim i As Integer
For i = 0 To 2
    Print ai(i); al(i); aq(i); as1(i); ad(i); au(i); ab(i); Len(ass(i)); "["; ass(i); "]"; "["; ax(i); "]"; Len(ax(i))
Next
ai(1) = 32767: al(1) = 2147483647: aq(1) = 9223372036854775807: as1(1) = 1.25: ad(1) = 0.1
au(1) = 4294967295: ab(1) = -128: ass(1) = "hi": ax(1) = "abcdefg"
Print ai(1); al(1); aq(1); as1(1); ad(1); au(1); ab(1); "["; ass(1); "]"; "["; ax(1); "]"
Print ai(0); ai(2); ass(2) = ""
SYSTEM
