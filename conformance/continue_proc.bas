' probes: _CONTINUE inside a SUB and a FUNCTION, in a loop with GOSUB and EXIT
$CONSOLE:ONLY
PRINT Total%(5)
Show 4
SYSTEM

Function Total% (n%)
    Dim i%, t%
    For i% = 1 To n%
        If i% MOD 2 = 0 Then _Continue
        t% = t% + i%
    Next
    Total% = t%
End Function

Sub Show (n As Integer)
    Dim i As Integer
    While i < n
        i = i + 1
        Select Case i
            Case 1, 3
                _Continue
        End Select
        If i = 4 Then Exit Sub
        PRINT "show"; i
    Wend
End Sub
