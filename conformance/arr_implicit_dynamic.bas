' Probes implicit arrays under $DYNAMIC: dynamic, allocated by the statement that first uses the name (not before; error 10 when that statement runs twice), REDIM allowed, ERASE frees
$CONSOLE:ONLY
'$DYNAMIC
On Error GoTo h
Print "start"
If 0 Then x(3) = 1
x(2) = 2
Print UBound(x)
Dim i As Long
For i = 1 To 2
    q(2) = i
    Print q(2); UBound(q)
Next
y(1) = 5
y(2) = 6
Print y(1); y(2); UBound(y)
ReDim y(1 To 2)
Print UBound(y); y(1)
Erase y
Print UBound(y)
Print w(1)
Print UBound(w)
Erase w
Print UBound(w)
Print r(1, 1) + 1
Print UBound(r, 2)
SYSTEM
h:
Print "err"; Err
Resume Next
