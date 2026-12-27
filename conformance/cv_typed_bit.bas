' _CV(_BIT, string) and _CV(_UNSIGNED _BIT, string): the low bit of the first byte, as a 64-bit integer (-1 or 0, 1 or 0 unsigned)
$CONSOLE:ONLY
Dim q As _Integer64, u As _Unsigned _Integer64
Dim i As Integer

Print "raw byte strings"
For i = 0 To 5
    Print i; _CV(_BIT, Chr$(i)); _CV(_UNSIGNED _BIT, Chr$(i))
Next
Print _CV(_BIT, Chr$(255)); _CV(_UNSIGNED _BIT, Chr$(255)); _CV(_BIT, Chr$(254)); _CV(_UNSIGNED _BIT, Chr$(254))
Print "round trips"
Print _CV(_BIT, _MK$(_BIT, 1)); _CV(_BIT, _MK$(_BIT, 0)); _CV(_BIT, _MK$(_BIT, -1))
Print _CV(_UNSIGNED _BIT, _MK$(_UNSIGNED _BIT, 1)); _CV(_UNSIGNED _BIT, _MK$(_UNSIGNED _BIT, 0)); _CV(_UNSIGNED _BIT, _MK$(_UNSIGNED _BIT, -1))
Print "longer than the width"
Print _CV(_BIT, Chr$(1) + "xyz"); _CV(_UNSIGNED _BIT, Chr$(3) + "xyz")
Print "result types"
q = _CV(_BIT, Chr$(1))
u = _CV(_UNSIGNED _BIT, Chr$(1))
Print q, u
Print _CV(_BIT, Chr$(1)) * 5, _CV(_UNSIGNED _BIT, Chr$(1)) * 5, _CV(_BIT, Chr$(1)) < 0
SYSTEM
