' Probes REDIM _PRESERVE on 1-D arrays: growth, shrink, changed lower bound, no previous array, a TYPE-suffix array, UBOUND/LBOUND after
$CONSOLE:ONLY
ReDim a(1 To 3) As Long
Dim i As Long
For i = 1 To 3: a(i) = i * 10: Next
ReDim _Preserve a(1 To 5) As Long
Show a()
a(4) = 44: a(5) = 55
ReDim _Preserve a(1 To 2) As Long
Show a()
ReDim _Preserve a(1 To 4) As Long
Show a()
ReDim _Preserve a(3 To 6) As Long
Show a()
ReDim _Preserve a(0 To 3) As Long
Show a()
ReDim _Preserve a(-2 To 1) As Long
Show a()
ReDim _Preserve a(5 To 5) As Long
Show a()
ReDim _Preserve a(5 To 5) As Long
Show a()
ReDim _Preserve b(2 To 4) As Integer
Print LBound(b); UBound(b); b(2); b(3); b(4)
b(3) = 7
ReDim _Preserve b%(2 To 6)
Print LBound(b); UBound(b); b(2); b(3); b(4); b(6)
ReDim _Preserve d(0 To 2) As Double
d(1) = 1.5
ReDim _Preserve d(0 To 3) As Double
Print d(0); d(1); d(2); d(3)
Dim n As Long
n = 3
ReDim _Preserve d(0 To n * 2) As Double
Print UBound(d); d(1)
SYSTEM

Sub Show (x() As Long)
    Dim i As Long
    Print LBound(x); UBound(x);
    For i = LBound(x) To UBound(x)
        Print x(i);
    Next
    Print
End Sub
