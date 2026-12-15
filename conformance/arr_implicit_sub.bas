' Probes implicit arrays in SUBs: local and not allocated (every subscript raises error 9), a module implicit array is not visible, a later REDIM allocates the local one, fresh on each call
$CONSOLE:ONLY
On Error GoTo h
x(5) = 1.5
Print UBound(x)
Show1
Show1
Show2
Print x(5)
SYSTEM
h:
Print "err"; Err
Resume Next

Sub Show1
    Print "a"
    Print q(3)
    q(3) = 4
    Print "b"
    Print q(3); UBound(q)
    Print UBound(x)
End Sub

Sub Show2
    ReDim r(1 To 2)
    r(1) = 3
    Print r(1); UBound(r)
    s%(2) = 1
    ReDim s%(0 To 3)
    s%(2) = 5
    Print s%(2); UBound(s%)
End Sub
