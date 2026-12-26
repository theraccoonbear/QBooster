' _MK$(type, value) for _BYTE, the _UNSIGNED types, _OFFSET and _UNSIGNED _OFFSET: length and every byte via ASC; values wrap to the type, floats round to even. _BIT types: mk_typed_bits.
$CONSOLE:ONLY
Dim b As _Byte, ub As _Unsigned _Byte, ui As _Unsigned Integer, ul As _Unsigned Long
Dim u64 As _Unsigned _Integer64, o As _Offset, uo As _Unsigned _Offset
Dim d As Double, s As Single

Sub Dump (s As String)
    Dim i As Integer
    Print Len(s);
    For i = 1 To Len(s)
        Print Asc(s, i);
    Next
    Print
End Sub

Print "_BYTE"
Dump _MK$(_BYTE, 0)
Dump _MK$(_BYTE, -1)
Dump _MK$(_BYTE, 127)
Dump _MK$(_BYTE, -128)
Dump _MK$(_BYTE, 128)
Dump _MK$(_BYTE, 300)
Dump _MK$(_BYTE, 3.5)
Dump _MK$(_BYTE, 2.5)
Dump _MK$(_BYTE, -2.5)
Print "_UNSIGNED _BYTE"
Dump _MK$(_UNSIGNED _BYTE, 0)
Dump _MK$(_UNSIGNED _BYTE, 255)
Dump _MK$(_UNSIGNED _BYTE, 256)
Dump _MK$(_UNSIGNED _BYTE, -1)
Dump _MK$(_UNSIGNED _BYTE, 65.5)
Dump _MK$(_UNSIGNED _BYTE, 2.5)
Dump _MK$(_UNSIGNED _BYTE, 3.5)
Print "_UNSIGNED INTEGER"
Dump _MK$(_UNSIGNED INTEGER, 0)
Dump _MK$(_UNSIGNED INTEGER, 65535)
Dump _MK$(_UNSIGNED INTEGER, 65536)
Dump _MK$(_UNSIGNED INTEGER, -1)
Dump _MK$(_UNSIGNED INTEGER, &H1234)
Dump _MK$(_UNSIGNED INTEGER, 40000)
Dump _MK$(_UNSIGNED INTEGER, 2.5)
Dump _MK$(_UNSIGNED INTEGER, 3.5)
Print "_UNSIGNED LONG"
Dump _MK$(_UNSIGNED LONG, 0)
Dump _MK$(_UNSIGNED LONG, 4294967295)
Dump _MK$(_UNSIGNED LONG, 4294967296)
Dump _MK$(_UNSIGNED LONG, -1)
Dump _MK$(_UNSIGNED LONG, &H12345678)
Dump _MK$(_UNSIGNED LONG, 3000000000)
Dump _MK$(_UNSIGNED LONG, 2.5)
Dump _MK$(_UNSIGNED LONG, 3.5)
Print "_UNSIGNED _INTEGER64"
Dump _MK$(_UNSIGNED _INTEGER64, 0)
Dump _MK$(_UNSIGNED _INTEGER64, -1)
Dump _MK$(_UNSIGNED _INTEGER64, 9223372036854775807)
Dump _MK$(_UNSIGNED _INTEGER64, &H123456789ABCDEF0&&)
Dump _MK$(_UNSIGNED _INTEGER64, 4294967296)
Dump _MK$(_UNSIGNED _INTEGER64, 2.5)
Dump _MK$(_UNSIGNED _INTEGER64, 3.5)
Print "_OFFSET"
Dump _MK$(_OFFSET, 0)
Dump _MK$(_OFFSET, -1)
Dump _MK$(_OFFSET, &H123456789ABCDEF0&&)
Dump _MK$(_OFFSET, 9223372036854775807)
Dump _MK$(_OFFSET, 2.5)
Dump _MK$(_OFFSET, 3.5)
Print "_UNSIGNED _OFFSET"
Dump _MK$(_UNSIGNED _OFFSET, 0)
Dump _MK$(_UNSIGNED _OFFSET, -1)
Dump _MK$(_UNSIGNED _OFFSET, &H123456789ABCDEF0&&)
Dump _MK$(_UNSIGNED _OFFSET, 2.5)
Dump _MK$(_UNSIGNED _OFFSET, 3.5)
Print "variables"
b = -100: ub = 200: ui = 60000: ul = 3000000000: u64 = 12345678901234: o = -7: uo = 77
Dump _MK$(_BYTE, b)
Dump _MK$(_UNSIGNED _BYTE, ub)
Dump _MK$(_UNSIGNED INTEGER, ui)
Dump _MK$(_UNSIGNED LONG, ul)
Dump _MK$(_UNSIGNED _INTEGER64, u64)
Dump _MK$(_OFFSET, o)
Dump _MK$(_UNSIGNED _OFFSET, uo)
Print "conversions between types"
d = 70000.5: s = 300.5
Dump _MK$(_BYTE, ul)
Dump _MK$(_UNSIGNED _BYTE, ui)
Dump _MK$(_UNSIGNED INTEGER, b)
Dump _MK$(_UNSIGNED LONG, b)
Dump _MK$(_UNSIGNED INTEGER, d)
Dump _MK$(_UNSIGNED _BYTE, s)
Dump _MK$(_UNSIGNED LONG, d)
Dump _MK$(_UNSIGNED _INTEGER64, d)
Dump _MK$(_OFFSET, d)
Dump _MK$(_UNSIGNED _OFFSET, b)
Print "same bytes as the signed forms"
Print _MK$(_UNSIGNED INTEGER, 1234) = MKI$(1234); _MK$(_UNSIGNED LONG, 123456) = MKL$(123456); _MK$(_BYTE, 65) = "A"; _MK$(_UNSIGNED _BYTE, 65) = "A"
Print _MK$(_OFFSET, -5) = _MK$(_INTEGER64, -5); _MK$(_UNSIGNED _INTEGER64, 5) = _MK$(_INTEGER64, 5)
SYSTEM
