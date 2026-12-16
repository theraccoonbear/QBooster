' probes: _CONTINUE runs the loop test (LOOP WHILE/UNTIL at the bottom, DO WHILE at the top) and the FOR step
$CONSOLE:ONLY
Dim i As Integer, g As Integer, k As Long
i = 0: g = 0
Do
    i = i + 1: g = g + 1
    If g > 10 Then Exit Do
    PRINT "lw"; i
    If i = 2 Then _Continue
    PRINT "lw-tail"; i
Loop While i < 2
PRINT "after lw"; i; g
i = 0: g = 0
Do
    i = i + 1: g = g + 1
    If g > 10 Then Exit Do
    If i = 2 Then _Continue
Loop Until i >= 2
PRINT "after lu"; i; g
i = 0: g = 0
Do While i < 2
    i = i + 1: g = g + 1
    If g > 10 Then Exit Do
    _Continue
Loop
PRINT "after dw"; i; g
For i = 1 To 3
    _Continue
Next
PRINT "after for"; i
For k = 1 To 3
    k = k + 1
    PRINT "kbody"; k
    _Continue
Next
PRINT "after k"; k
SYSTEM
