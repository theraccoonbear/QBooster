' _CV(type, string) for INTEGER, LONG, _INTEGER64, SINGLE, DOUBLE and _FLOAT: round trips through _MK$, raw byte strings, bytes beyond the width ignored, the result type.
$CONSOLE:ONLY
Dim t As String, q As _Integer64, f As _Float

Print "round trips"
Print _CV(INTEGER, _MK$(INTEGER, 0)); _CV(INTEGER, _MK$(INTEGER, -5)); _CV(INTEGER, _MK$(INTEGER, 32767)); _CV(INTEGER, _MK$(INTEGER, -32768))
Print _CV(LONG, _MK$(LONG, 0)); _CV(LONG, _MK$(LONG, -70000)); _CV(LONG, _MK$(LONG, 2147483647)); _CV(LONG, _MK$(LONG, -2147483647 - 1))
Print _CV(_INTEGER64, _MK$(_INTEGER64, 0)); _CV(_INTEGER64, _MK$(_INTEGER64, -5000000000)); _CV(_INTEGER64, _MK$(_INTEGER64, 9223372036854775807))
Print _CV(SINGLE, _MK$(SINGLE, 3.25)); _CV(SINGLE, _MK$(SINGLE, -0.5)); _CV(SINGLE, _MK$(SINGLE, 0.1)); _CV(SINGLE, _MK$(SINGLE, 16777217))
Print _CV(DOUBLE, _MK$(DOUBLE, -2.5)); _CV(DOUBLE, _MK$(DOUBLE, 0.1)); _CV(DOUBLE, _MK$(DOUBLE, 3.14159265358979)); _CV(DOUBLE, _MK$(DOUBLE, 1E-310))
Print _CV(_FLOAT, _MK$(_FLOAT, 0)); _CV(_FLOAT, _MK$(_FLOAT, -1.5)); _CV(_FLOAT, _MK$(_FLOAT, 0.1)); _CV(_FLOAT, _MK$(_FLOAT, 3.14159265358979323846##))
Print _CV(_FLOAT, _MK$(_FLOAT, 0.1)) = 0.1##; _CV(_FLOAT, _MK$(_FLOAT, 0.1)) = 0.1

Print "raw byte strings"
Print _CV(INTEGER, "AB"); _CV(INTEGER, Chr$(255) + Chr$(255)); _CV(INTEGER, Chr$(0) + Chr$(128))
Print _CV(LONG, "ABCD"); _CV(LONG, Chr$(0) + Chr$(0) + Chr$(0) + Chr$(128))
Print _CV(_INTEGER64, "ABCDEFGH"); _CV(_INTEGER64, Chr$(255) + Chr$(255) + Chr$(255) + Chr$(255) + Chr$(255) + Chr$(255) + Chr$(255) + Chr$(127))
Print _CV(SINGLE, Chr$(0) + Chr$(0) + Chr$(192) + Chr$(63))
Print _CV(DOUBLE, Chr$(0) + Chr$(0) + Chr$(0) + Chr$(0) + Chr$(0) + Chr$(0) + Chr$(248) + Chr$(63))

Print "longer than the width"
Print _CV(INTEGER, "ABCD"); _CV(LONG, "ABCDEFGH"); _CV(_INTEGER64, "ABCDEFGHIJ"); _CV(SINGLE, MKD$(1)); _CV(DOUBLE, MKS$(1) + MKS$(2))
Print _CV(_FLOAT, _MK$(_FLOAT, 2.5) + "xyz")

Print "result types"
q = _CV(_INTEGER64, MKD$(1))
Print q
f = _CV(_FLOAT, _MK$(_FLOAT, 1) )
Print f
Print _CV(INTEGER, MKI$(7)) + 1, _CV(LONG, MKL$(7)) * 100000, _CV(_INTEGER64, _MK$(_INTEGER64, 7)) * 1000000000000, _CV(SINGLE, MKS$(7)) / 2

Print "records"
t = _MK$(INTEGER, -3) + _MK$(LONG, 100000) + _MK$(_INTEGER64, -7) + _MK$(SINGLE, 2.5) + _MK$(DOUBLE, -1.25)
Print Len(t)
Print _CV(INTEGER, Mid$(t, 1, 2)); _CV(LONG, Mid$(t, 3, 4)); _CV(_INTEGER64, Mid$(t, 7, 8)); _CV(SINGLE, Mid$(t, 15, 4)); _CV(DOUBLE, Mid$(t, 19, 8))
SYSTEM
