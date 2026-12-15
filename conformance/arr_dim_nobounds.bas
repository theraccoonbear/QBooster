' Probes DIM and REDIM name() with no bounds: qb64pe declares a plain variable (not an array), so a later REDIM makes a separate array and an unsubscripted use stays the variable; SHARED, STRING, mixed with bounded names, no AS
$CONSOLE:ONLY
Dim a() As Long
Dim Shared sh() As Single
Dim m() As String, k(1 To 2) As Integer, z() As Double
Dim c()
a = 5
m = "scalar"
z = 1.5
c = 2.5
Print a; "["; m; "]"; z; c; UBound(k)
ReDim a(1 To 3) As Long
a(1) = 7
Print a; LBound(a); UBound(a); a(1); a(3)
ReDim m(1 To 2, 0 To 1) As String
m(2, 1) = "q"
Print "["; m; "]"; UBound(m, 1); UBound(m, 2); "["; m(2, 1); "]"
sh = 4
SetSh 4
Print sh; LBound(sh); UBound(sh); sh(4)
Local
Print UBound(c)
ReDim r() As Long
ReDim rs()
r = 3
rs = 2.5
Print r; rs; UBound(r)
SYSTEM

Sub SetSh (n As Long)
    Print sh
    ReDim sh(1 To n) As Single
    sh(n) = 2.5
    Print LBound(sh); UBound(sh); sh(n)
End Sub

Sub Local
    Dim t() As Long
    Dim u() As String
    t = 3
    u = "loc"
    ReDim t(0 To 2) As Long
    ReDim u(1 To 1) As String
    t(2) = 5
    u(1) = "loc2"
    Print t; UBound(t); t(2); u; u(1)
End Sub
