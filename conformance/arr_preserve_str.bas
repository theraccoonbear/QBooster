' Probes REDIM _PRESERVE on STRING arrays: kept strings, new elements empty, shrink drops, 2-D, suffix array
$CONSOLE:ONLY
ReDim s(1 To 3) As String
Dim i As Long
s(1) = "one": s(2) = "two": s(3) = "three"
ReDim _Preserve s(1 To 5) As String
Show s()
s(5) = "five"
ReDim _Preserve s(1 To 2) As String
Show s()
ReDim _Preserve s(1 To 4) As String
Show s()
ReDim _Preserve s(0 To 3) As String
Show s()
ReDim _Preserve g$(1 To 2)
g$(1) = "x" + "y": g$(2) = "z"
ReDim _Preserve g$(1 To 3)
Print g$(1); g$(2); "["; g$(3); "]"; LBound(g$); UBound(g$)
ReDim q(1 To 2, 1 To 2) As String
q(1, 1) = "a": q(2, 1) = "b": q(1, 2) = "c": q(2, 2) = "d"
ReDim _Preserve q(1 To 3, 1 To 2) As String
For i = 1 To 3: Print "["; q(i, 1); "]["; q(i, 2); "]";: Next
Print
ReDim _Preserve q(1 To 2, 1 To 3) As String
For i = 1 To 2: Print "["; q(i, 1); "]["; q(i, 2); "]["; q(i, 3); "]";: Next
Print
SYSTEM

Sub Show (x() As String)
    Dim i As Long
    Print LBound(x); UBound(x);
    For i = LBound(x) To UBound(x)
        Print "["; x(i); "]";
    Next
    Print
End Sub
