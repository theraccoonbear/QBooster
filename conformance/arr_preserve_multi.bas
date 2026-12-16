' Probes REDIM _PRESERVE on 2-D and 3-D arrays: elements are copied in memory order (first subscript fastest), so they move when a lower dimension changes
$CONSOLE:ONLY
ReDim m(1 To 2, 1 To 3) As Long
Dim i As Long, j As Long, k As Long
For i = 1 To 2: For j = 1 To 3: m(i, j) = i * 10 + j: Next: Next
Show m()
ReDim _Preserve m(1 To 2, 1 To 4) As Long
Show m()
ReDim _Preserve m(1 To 3, 1 To 4) As Long
Show m()
ReDim _Preserve m(1 To 2, 1 To 4) As Long
Show m()
ReDim _Preserve m(1 To 1, 1 To 4) As Long
Show m()
ReDim _Preserve m(0 To 2, 0 To 2) As Long
Show m()
ReDim _Preserve m(5 To 6, 7 To 9) As Long
Show m()
ReDim _Preserve m(1 To 4, 1 To 4) As Long
Show m()
ReDim t(1 To 2, 1 To 2, 1 To 2) As Integer
For i = 1 To 2: For j = 1 To 2: For k = 1 To 2: t(i, j, k) = i * 100 + j * 10 + k: Next: Next: Next
ReDim _Preserve t(1 To 2, 1 To 3, 1 To 2) As Integer
For k = 1 To 2: For j = 1 To 3: For i = 1 To 2: Print t(i, j, k);: Next: Next: Next
Print
ReDim _Preserve t(1 To 3, 1 To 2, 1 To 1) As Integer
For k = 1 To 1: For j = 1 To 2: For i = 1 To 3: Print t(i, j, k);: Next: Next: Next
Print
SYSTEM

Sub Show (x() As Long)
    Dim i As Long, j As Long
    Print LBound(x, 1); UBound(x, 1); LBound(x, 2); UBound(x, 2)
    For i = LBound(x, 1) To UBound(x, 1)
        For j = LBound(x, 2) To UBound(x, 2)
            Print x(i, j);
        Next
        Print
    Next
End Sub
