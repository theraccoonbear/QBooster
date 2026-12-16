' Probes REDIM _PRESERVE on an erased dynamic array, on a static array (error 10), in a SUB on a parameter, and with an ON ERROR handler
$CONSOLE:ONLY
ReDim a(1 To 3) As Long
a(2) = 5
Erase a
ReDim _Preserve a(1 To 4) As Long
Print LBound(a); UBound(a); a(1); a(2); a(4)
ReDim _Preserve a(1 To 2) As Long
a(2) = 9
Erase a
Erase a
ReDim _Preserve a(2 To 3) As Long
Print LBound(a); UBound(a); a(2); a(3)
ReDim s(1 To 2) As String
s(1) = "k"
Erase s
ReDim _Preserve s(1 To 3) As String
Print "["; s(1); "]"; UBound(s)
Dim st(1 To 3) As Long
st(1) = 4
On Error GoTo h
ReDim _Preserve st(1 To 5) As Long
Print "after"; UBound(st); st(1)
On Error GoTo 0
ReDim w(1 To 2) As Long
w(1) = 6: w(2) = 7
Grow w()
Print LBound(w); UBound(w); w(1); w(2); w(5)
Grow w()
Print LBound(w); UBound(w); w(1); w(2); w(5); w(8)
SYSTEM

h:
Print "err"; Err
Resume Next

Sub Grow (x() As Long)
    ReDim _Preserve x(LBound(x) To UBound(x) + 3) As Long
    x(UBound(x)) = 1
End Sub
