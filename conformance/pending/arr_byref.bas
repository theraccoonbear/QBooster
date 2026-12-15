' Probes array elements passed by reference to SUB and FUNCTION: callee writes are visible to the caller; expressions are passed by value
$CONSOLE:ONLY
Dim a(1 To 3) As Integer
Dim m(0 To 1, 0 To 1) As Single
Dim s(0 To 1) As String
Dim i As Integer
a(1) = 1: a(2) = 2: a(3) = 3
Incr a(2)
Print a(1); a(2); a(3)
i = 3
Incr a(i)
Print a(3)
Incr a(i - 1)
Print a(2)
Incr (a(1))
Print a(1)
Incr a(1) + 0
Print a(1)
m(1, 0) = 1.5
Scale m(1, 0)
Print m(1, 0); m(0, 0)
s(1) = "ab"
Twice s(1)
Print s(1); "["; s(0); "]"
Swap2 a(1), a(3)
Print a(1); a(3)
Print Bump%(a(2)); a(2)
SYSTEM

Sub Incr (x As Integer)
    x = x + 1
End Sub

Sub Scale (x As Single)
    x = x * 2
End Sub

Sub Twice (x As String)
    x = x + x
End Sub

Sub Swap2 (x As Integer, y As Integer)
    Dim t As Integer
    t = x: x = y: y = t
End Sub

Function Bump% (x As Integer)
    x = x + 100
    Bump% = x
End Function
