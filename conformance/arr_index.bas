' Probes array subscripts: float subscripts rounded to even, subscripts of each integer type, expressions and function calls as subscripts, elements in expressions, SELECT, FOR bounds and builtins
$CONSOLE:ONLY
Dim a(-1 To 4) As Integer
Dim s(0 To 2) As String
Dim m(1 To 2, 1 To 3) As Double
Dim i As Integer, l As Long, q As _Integer64, f As Single, d As Double
For i = -1 To 4: a(i) = i * 10: Next
f = 1.5: Print a(f);
f = 2.5: Print a(f);
f = -0.5: Print a(f);
d = 3.4999: Print a(d);
d = 0.5: Print a(d)
Print a(1.5); a(2.5); a(3.5); a(-1.5 + 1)
l = 4: q = 3: Print a(l); a(q); a(l - q); a(l \ 2)
Print a(Len("abc")); a(Abs(-2)); a(a(0) + 1)
a(2.5) = 99: Print a(2)
a(l) = a(l) + a(q): Print a(4)
s(0) = "x": s(1) = "yz": s(2) = s(0) + s(1)
Print s(2); Len(s(2)); UCase$(s(2)); Mid$(s(2), 2, 1); Left$(s(1), 1)
Print s(1) = "yz"; s(0) < s(1); s(2) <> "xyz"
m(2, 3) = 1.25: m(1, 1) = m(2, 3) * 2
Print m(2, 3); m(1, 1); m(1, 1) + m(2, 3) / 2
For i = a(-1) To a(0) + 2
    Print i;
Next
Print
Select Case a(3)
    Case 30: Print "thirty"
    Case Else: Print "other"
End Select
If a(4) > 60 Then Print "big" Else Print "small"
i = 0
Do While a(i) < 30
    i = i + 1
Loop
Print i
Print Str$(a(1)); Str$(m(1, 1)); Chr$(a(1) + 55)
SYSTEM
