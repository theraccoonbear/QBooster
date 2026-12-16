' Probes OPTION BASE: applies from its position in the source to later DIM/REDIM without TO and to implicit arrays; a bare 0 stays 0 TO 0; explicit TO unchanged; OPTION BASE 0 restores; SUBs follow source order
$CONSOLE:ONLY
Dim e(3) As Long
Print "e"; LBound(e); UBound(e)
Option Base 1
Dim a(5) As Long
Dim b(0) As Long
Dim c(2, 0, 3) As Long
Dim d(1 To 3) As Long
Dim f(0 To 0) As Long
Dim h(-1 To 2, 4) As Long
ReDim k(7) As Long
ReDim l(0) As Long
Dim n As Long
n = 4
ReDim p(n) As String
Print LBound(a); UBound(a)
Print LBound(b); UBound(b)
Print LBound(c, 1); UBound(c, 1); LBound(c, 2); UBound(c, 2); LBound(c, 3); UBound(c, 3)
Print LBound(d); UBound(d); LBound(f); UBound(f)
Print LBound(h, 1); UBound(h, 1); LBound(h, 2); UBound(h, 2)
Print LBound(k); UBound(k); LBound(l); UBound(l); LBound(p); UBound(p)
x(3) = 2
Print LBound(x); UBound(x)
z(2, 2) = 1
Print LBound(z, 1); UBound(z, 1); LBound(z, 2); UBound(z, 2)
Print "e"; LBound(e); UBound(e)
Sub1
Option Base 0
Dim m(4) As Long
Print LBound(m); UBound(m)
Sub2
Option Base 1
w(1) = 3
Print LBound(w); UBound(w)
SYSTEM

Option Base 0

Sub Sub1
    Dim s(3) As Long
    Print LBound(s); UBound(s)
End Sub

Option Base 1

Sub Sub2
    Dim s(3) As Long
    Print LBound(s); UBound(s)
End Sub
