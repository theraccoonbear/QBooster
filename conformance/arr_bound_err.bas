' Probes LBOUND/UBOUND dimension arguments (out of range, float) and REDIM with a one-element and an empty range, trapped with ON ERROR
$CONSOLE:ONLY
Dim m(1 To 2, 3 To 7) As Integer
Dim v As Long, f As Single
On Error GoTo h
v = 99: v = LBound(m, 0): Print "lbound 0:"; v
v = 99: v = UBound(m, 3): Print "ubound 3:"; v
v = 99: v = UBound(m, -1): Print "ubound -1:"; v
f = 1.5: Print UBound(m, f); LBound(m, f)
f = 2.5: Print UBound(m, f); LBound(m, f)
Print UBound(m, 1.4); UBound(m, 2)
Dim lo As Integer, hi As Integer
ReDim r(1 To 3) As Integer
r(3) = 4
lo = 2: hi = 2
ReDim r(lo To hi) As Integer
Print "single:"; LBound(r); UBound(r); r(2)
lo = 3
ReDim r(lo To hi) As Integer
Print "empty:"; LBound(r); UBound(r)
Print "done"
SYSTEM

h:
Print "err"; Err
Resume Next
