' Probes TYPE with a field of each type: default init, field assignment, whole-TYPE assignment copies, mutation after copy
$CONSOLE:ONLY
Type Rec
    i As Integer
    l As Long
    q As _Integer64
    s As Single
    d As Double
    u As _Unsigned Long
    b As _Byte
    t As String
    f As String * 3
End Type
Dim a As Rec, b As Rec
Print a.i; a.l; a.q; a.s; a.d; a.u; a.b; "["; a.t; "]"; "["; a.f; "]"; Len(a.f)
a.i = -5: a.l = 70000: a.q = 5000000000: a.s = 1.5: a.d = 2.25: a.u = 4000000000: a.b = 100
a.t = "text": a.f = "abcdef"
Print a.i; a.l; a.q; a.s; a.d; a.u; a.b; "["; a.t; "]"; "["; a.f; "]"
b = a
Print b.i; b.l; b.q; b.s; b.d; b.u; b.b; "["; b.t; "]"; "["; b.f; "]"
b.i = 1: b.t = "other"
Print a.i; "["; a.t; "]"; b.i; "["; b.t; "]"
SYSTEM
