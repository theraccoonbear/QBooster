' Probes REDIM: computed bounds incl. double to integer bound rounding, contents reset, REDIM SHARED, 4-D REDIM
$CONSOLE:ONLY
ReDim Shared sh(0) As Single
ReDim lat(0, 0, 0, 0) As Single
ReDim d(1 To 3) As Integer
Dim n As Integer, i As Integer
Print UBound(sh); UBound(lat, 1); UBound(lat, 4)
d(1) = 5: d(2) = 6: d(3) = 7
Print d(1); d(2); d(3)
ReDim d(1 To 3) As Integer
Print d(1); d(2); d(3)
ReDim d(0 To 5) As Integer
Print LBound(d); UBound(d)
For n = 1 To 4
    ReDim lat(0 To 1, 0 To 3, 0 To 4 * 2 ^ (n - 1), 0 To 2 * 2 ^ (n - 1)) As Single
    Print n; UBound(lat, 2); UBound(lat, 3); UBound(lat, 4)
Next
ReDim r(0 To 2.5) As Integer
Print UBound(r)
ReDim r(0 To 3.5) As Integer
Print UBound(r)
ReDim r(0 To 2.4999) As Integer
Print UBound(r)
ReDim r(0 To 3 \ 2 + 1.5) As Integer
Print UBound(r)
ReDim r(0 To 3 / 2) As Integer
Print UBound(r)
ReDim sh(0 To 9) As Single
sh(9) = 3.5
ShowSh
ReDim sh(0 To 2) As Single
ShowSh
Dim m As Long
m = 6
ReDim q(1 To m \ 2, -m To m) As String
Print LBound(q, 1); UBound(q, 1); LBound(q, 2); UBound(q, 2)
q(3, -6) = "end"
Print q(3, -6); "["; q(1, 1); "]"
ReDim q(1 To 1, 1 To 1) As String
Print "["; q(1, 1); "]"
SYSTEM

Sub ShowSh
    Print LBound(sh); UBound(sh); sh(UBound(sh))
End Sub
