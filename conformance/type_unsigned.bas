' Probes TYPE elements of _BYTE, the _UNSIGNED types and _OFFSET: default values, wrapping stores, expressions, array elements, by-reference arguments
$CONSOLE:ONLY
Type URec
    b As _Byte
    ub As _Unsigned _Byte
    ui As _Unsigned Integer
    ul As _Unsigned Long
    uq As _Unsigned _Integer64
    o As _Offset
    uo As _Unsigned _Offset
    arr(1 To 3) As _Unsigned Integer
End Type
Dim a As URec, c(2) As URec
Print a.b; a.ub; a.ui; a.ul; a.uq; a.o; a.uo; a.arr(2)
a.b = 200: a.ub = 300: a.ui = -1: a.ul = -1: a.uq = -1: a.o = -5: a.uo = 7
a.arr(1) = 65535: a.arr(3) = 70000
Print a.b; a.ub; a.ui; a.ul; a.uq; a.o; a.uo; a.arr(1); a.arr(3)
Print a.ub + a.b; a.ui * 2; a.ul + 1; a.uq \ 2; a.b - a.ub; a.arr(1) + a.arr(3)
c(1) = a
c(2).ul = c(1).ul - 5
Print c(1).b; c(1).uq; c(2).ul; c(0).ub
Bump a.ub
Bump a.ui
BumpU a.ul
BumpU c(2).ul
Print a.ub; a.ui; a.ul; c(2).ul
SYSTEM

Sub Bump (v As _Unsigned _Byte)
    v = v + 1
End Sub

Sub BumpU (v As _Unsigned Long)
    v = v + 10
End Sub
