' CVI/CVL/CVS/CVD: round trips through MK*$, arbitrary byte strings, and extra bytes beyond the width being ignored.
$CONSOLE:ONLY
Dim v As Double, z As Double, i As Integer
Dim t As String

Print "round trips"
Print CVI(MKI$(0)); CVI(MKI$(1)); CVI(MKI$(-5)); CVI(MKI$(32767)); CVI(MKI$(-32768))
Print CVL(MKL$(0)); CVL(MKL$(-70000)); CVL(MKL$(2147483647)); CVL(MKL$(&H80000000))
Print CVS(MKS$(0)); CVS(MKS$(3.25)); CVS(MKS$(-0.5)); CVS(MKS$(0.1)); CVS(MKS$(16777217)); CVS(MKS$(1E-45))
Print CVD(MKD$(0)); CVD(MKD$(-2.5)); CVD(MKD$(0.1)); CVD(MKD$(3.14159265358979)); CVD(MKD$(1E-310))
Print CVD(MKD$(0.1)) = 0.1; CVS(MKS$(0.1)) = 0.1; CVS(MKS$(0.1)) = 0.1!

Print "specials"
z = 0
v = 1E308
v = v * 10
Print CVD(MKD$(v)) = v; CVD(MKD$(-v)) = -v; CVS(MKS$(v)) = v; CVS(MKS$(-v)) = -v
Print CVD(MKD$(v - v)) = CVD(MKD$(v - v)); CVD(MKD$(-z))

Print "raw byte strings"
Print CVI("AB"); CVI(Chr$(255) + Chr$(255)); CVI(Chr$(0) + Chr$(128)); CVI(Chr$(0) + Chr$(0))
Print CVL("ABCD"); CVL(Chr$(255) + Chr$(255) + Chr$(255) + Chr$(127)); CVL(Chr$(0) + Chr$(0) + Chr$(0) + Chr$(128))
Print CVS(Chr$(0) + Chr$(0) + Chr$(192) + Chr$(63)); CVS("ABCD")
Print CVD(Chr$(0) + Chr$(0) + Chr$(0) + Chr$(0) + Chr$(0) + Chr$(0) + Chr$(248) + Chr$(63)); CVD("ABCDEFGH")

Print "longer than the width"
Print CVI("ABCD"); CVI(MKL$(1)); CVI(MKL$(65536 + 7))
Print CVL("ABCDEFGH"); CVL(MKD$(1))
Print CVS("ABCDEF"); CVS(MKD$(1))
Print CVD("ABCDEFGHIJ"); CVD(MKS$(1) + MKS$(2))
Print CVI(MKI$(4) + MKI$(9)); CVL(MKI$(1) + MKI$(1))

Print "concatenated records"
t = MKI$(-3) + MKL$(100000) + MKS$(2.5) + MKD$(-1.25)
Print Len(t)
Print CVI(Mid$(t, 1, 2)); CVL(Mid$(t, 3, 4)); CVS(Mid$(t, 7, 4)); CVD(Mid$(t, 11, 8))
Print CVI(t); CVL(Mid$(t, 3)); CVS(Right$(t, 12)); CVD(Right$(t, 8))
SYSTEM
