' CVI/CVL/CVS/CVD on a string shorter than the width: illegal function call (error 5), the statement is abandoned.
$CONSOLE:ONLY
Dim r As Double
On Error GoTo h
Print "a";
r = CVI("A")
Print "b";
r = CVI("")
Print "c";
r = CVL("ABC")
Print "d";
r = CVS("ABC")
Print "e";
r = CVD("ABCDEFG")
Print "f";
r = CVI(MKL$(1))
Print r
Print "g";
r = CVL(MKI$(1))
Print "h";
r = CVD(MKS$(1))
Print "i";
r = CVD(MKD$(1))
Print r
SYSTEM
h:
Print " err"; Err
Resume Next
