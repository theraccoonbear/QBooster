' probes: a SUB or FUNCTION called while an error is pending returns at once without running its body (#97)
$CONSOLE:ONLY
Dim es(1 To 3) As Integer
Dim sa(1 To 2) As String
Dim r As Integer
On Error GoTo h
es(1) = 3
Print "A"
Inc es(8)
Print es(1)
Print "B"
r = Twice(es(8))
Print r
Print "C"
Inc CVI("a")
Print "D"
r = Twice(CVI("a"))
Print r
Print "E"
Print Name$(sa(7)); "|"
Print "F"
r = Twice(es(2))
Print r
Inc es(2)
Print es(2)
Print "G"
r = 5
Print Twice(es(9)) + 1
Print r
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

Function Name$ (s As String)
    Print "Name body"
    Name$ = "n" + s
End Function
