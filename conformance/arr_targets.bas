' Probes array elements as statement targets: MID$ statement and LINE INPUT # into a STRING element, and both with an out-of-range subscript trapped with ON ERROR
$CONSOLE:ONLY
Dim s(1 To 3) As String
Dim i As Integer
s(1) = "abcdef": s(2) = "xyz"
Mid$(s(1), 2, 3) = "XYZW"
Mid$(s(2), 2) = "QQQQ"
Print s(1); " "; s(2)
Open "arr_targets.dat" For Output As #1
Print #1, "first line"
Print #1, "second"
Close #1
Open "arr_targets.dat" For Input As #1
Line Input #1, s(3)
i = 2
Line Input #1, s(i)
Print s(3); "|"; s(2)
On Error GoTo h
i = 4
Mid$(s(i), 1, 1) = "Z"
Print "after mid"; s(1)
Close #1
Open "arr_targets.dat" For Input As #1
Line Input #1, s(i)
Print "after line input"; s(1); s(2); s(3)
Close #1
Kill "arr_targets.dat"
SYSTEM

h:
Print "err"; Err
Resume Next
