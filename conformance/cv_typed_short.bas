' _CV(type, string) on a string shorter than the type: illegal function call (error 5), the statement is abandoned.
$CONSOLE:ONLY
Dim r As Double, f As _Float
On Error GoTo h
Print "a";
r = _CV(INTEGER, "A")
Print "b";
r = _CV(INTEGER, "")
Print "c";
r = _CV(LONG, "ABC")
Print "d";
r = _CV(_INTEGER64, "ABCDEFG")
Print "e";
r = _CV(SINGLE, "ABC")
Print "f";
r = _CV(DOUBLE, "ABCDEFG")
Print "g";
f = _CV(_FLOAT, String$(31, "A"))
Print "h";
f = _CV(_FLOAT, MKD$(1))
Print "i";
r = _CV(INTEGER, MKL$(1))
Print r
Print "j";
r = _CV(_INTEGER64, MKL$(1))
Print "k";
r = _CV(_INTEGER64, MKD$(1))
Print "l";
f = _CV(_FLOAT, String$(32, "A"))
Print "m";
f = _CV(_FLOAT, _MK$(_FLOAT, 1))
Print f
SYSTEM
h:
Print " err"; Err
Resume Next
