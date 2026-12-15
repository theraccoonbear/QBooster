' Probes TYPE elements of each supported type: default values, stores with conversion, element values in expressions (QB and C types), suffixed access, whole-TYPE copy of strings
$CONSOLE:ONLY
Type Rec
    i As Integer
    l As Long
    q As _Integer64
    s As Single
    d As Double
    f As _Float
    t As String
End Type
Dim a As Rec, b As Rec
Print a.i; a.l; a.q; a.s; a.d; a.f; "["; a.t; "]"; Len(a.t)
a.i = 2.5: a.l = 3.5: a.q = -7.5
a.s = 1 / 3: a.d = 1 / 3: a.f = 1 / 3
a.t = "text"
Print a.i; a.l; a.q
Print a.s; a.d; a.f
Print a.i * 3000; a.i / 3; a.s * 1.1; a.d + a.s; a.l \ 2; a.q Mod 4; -a.i; a.s ^ 2
Print a.i%; a.l&; a.q&&; a.s!; a.d#; a.t$; a.f##
Print Str$(a.s); Str$(a.q); Len(a.t + "!"); UCase$(a.t); Mid$(a.t, 2, 2)
If a.s = 1 / 3 Then Print "s eq" Else Print "s ne"
If a.d = 1 / 3 Then Print "d eq" Else Print "d ne"
Select Case a.l
    Case 4: Print "four"
    Case Else: Print "other"
End Select
a.i = 32767
a.l = a.i + 1
Print a.l; a.i + a.i; a.t < "u"; a.t = "text"
b = a
b.t = b.t + "2"
a.i = -1
Print b.i; b.l; b.q; b.s; b.d; b.f; b.t; a.i; a.t
SYSTEM
