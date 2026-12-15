' Probes UBOUND, LBOUND and element access on an ERASEd dynamic array, trapped with ON ERROR
$CONSOLE:ONLY
ReDim d(1 To 4) As Long
d(2) = 5
Erase d
On Error GoTo h
Dim v As Long
Print "ubound:"
v = UBound(d)
Print "after ubound"; v
Print "lbound:"
v = LBound(d)
Print "after lbound"; v
Print "element:"
v = d(2)
Print "after element"; v
Print "done"
SYSTEM

h:
Print "err"; Err
Resume Next
