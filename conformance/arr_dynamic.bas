' Probes dynamic arrays: DIM with computed bounds, ERASE of such an array deallocates it, local DIM and REDIM in a SUB start fresh on each call, REDIM of a parameter array changes the caller's array
$CONSOLE:ONLY
Dim n As Integer
n = 3
Dim v(1 To n) As Long
Dim w(n, n) As String
v(3) = 8: w(3, 3) = "w"
Print LBound(v); UBound(v); v(3); UBound(w, 1); UBound(w, 2); w(3, 3)
Erase v
On Error GoTo h
Print "ubound after erase:"; UBound(v)
On Error GoTo 0
ReDim v(0 To 1) As Long
Print UBound(v); v(1)
Calls 1
Calls 2
ReDim p(2) As Integer
p(2) = 5
Grow p(), 4
Print LBound(p); UBound(p); p(2); p(4)
Wipe p()
On Error GoTo h
Print "ubound after wipe:"; UBound(p)
Print "done"
SYSTEM

h:
Print "err"; Err
Resume Next

Sub Calls (k As Integer)
    Dim lc(1 To 3) As Integer
    Dim dyn(k To k + 1) As String
    ReDim rd(k) As Single
    Print "call"; k; lc(1); "["; dyn(k); "]"; rd(k); LBound(dyn); UBound(dyn); UBound(rd)
    lc(1) = 11: dyn(k) = "set": rd(k) = 1.5
    Print lc(1); dyn(k); rd(k)
End Sub

Sub Grow (x() As Integer, hi As Integer)
    ReDim x(1 To hi) As Integer
    x(2) = 20: x(4) = 40
End Sub

Sub Wipe (x() As Integer)
    Erase x
End Sub
