' probes: a SUB or FUNCTION called with a TYPE element argument whose subscript fails does not run (#97)
$CONSOLE:ONLY
Type Pt
    a As Integer
End Type
Dim es(1 To 3) As Pt
Dim r As Integer
On Error GoTo h
es(1).a = 3
Inc es(8).a
Print es(1).a
r = Twice(es(8).a)
Print r
Inc es(1).a
Print es(1).a
SYSTEM
h:
Print "err"; Err
Resume Next

Sub Inc (v As Integer)
    Print "Inc body"
    v = v + 100
End Sub

Function Twice% (v As Integer)
    Print "Twice body"
    Twice% = v * 2
End Function
