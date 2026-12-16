' probes: _CONTINUE in FOR, DO WHILE, DO UNTIL, LOOP WHILE, LOOP UNTIL, bare DO, WHILE, nested loops, IF and SELECT CASE
$CONSOLE:ONLY
Dim i As Integer, j As Integer
For i = 1 To 5
    If i = 2 Then _Continue
    PRINT "for"; i
Next
i = 0
Do While i < 5
    i = i + 1
    If i = 2 Then _Continue
    PRINT "dowhile"; i
Loop
i = 0
Do Until i >= 5
    i = i + 1
    If i = 2 Then _Continue
    PRINT "dountil"; i
Loop
i = 0
Do
    i = i + 1
    If i = 2 Then _Continue
    PRINT "loopwhile"; i
Loop While i < 5
i = 0
Do
    i = i + 1
    PRINT "loopuntil-pre"; i
    If i < 3 Then _Continue
    PRINT "loopuntil"; i
Loop Until i >= 5
i = 0
Do
    i = i + 1
    If i = 3 Then Exit Do
    If i = 1 Then _Continue
    PRINT "bare"; i
Loop
i = 0
While i < 5
    i = i + 1
    If i = 2 Then _Continue
    PRINT "while"; i
Wend
For i = 1 To 3
    For j = 1 To 3
        If j = 2 Then _Continue
        PRINT "nest"; i; j
    Next j
    PRINT "outer"; i
Next i
For i = 1 To 3
    Select Case i
        Case 2
            _Continue
        Case Else
            PRINT "sel"; i
    End Select
    PRINT "after sel"; i
Next
For i = 1 To 4
    If i > 1 Then
        If i = 2 Then
            _Continue
        Else
            PRINT "deep"; i
        End If
    End If
    PRINT "end of body"; i
Next
For i = 10 To 1 Step -4
    If i = 6 Then _Continue
    PRINT "step"; i
Next
For i = 1 To 3: If i = 2 Then _Continue
    PRINT "colon"; i
Next
For i = 1 To 2
    For j = 1 To 2
        Do
            If j = 1 Then _Continue
            PRINT "mix"; i; j
            Exit Do
        Loop Until 1
    Next
Next
For i = 1 To 2
    Do
        PRINT "inner"; i
        _Continue
        PRINT "skipped"
    Loop Until 1
    PRINT "after inner"; i
Next
SYSTEM
