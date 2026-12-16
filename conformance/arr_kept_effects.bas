' Probes SUBs and FUNCTIONs that read one element in several statements (kept element addresses, ADR-1220) while the subscript or the array changes between them: a FUNCTION changing the subscript by reference or REDIMming the array mid-expression, a SUB call, GOSUB, FOR, stores exchanging two subscripts, READ, a store through a parameter, ERASE, a STATIC array, an array parameter, and an ON ERROR handler that changes them before RESUME NEXT
$CONSOLE:ONLY
Type Cell
    v As Long
    w As Single
End Type
Dim Shared g(1 To 5) As Long
Dim Shared cs(1 To 3) As Cell
Dim Shared gi As Integer
Dim Shared fixup As Integer
Dim n As Integer, arr(1 To 3) As Integer
n = 5
ReDim Shared d(1 To n) As Long
On Error GoTo h
ResetG
ByRefIndex
ResetG
RedimMid
ResetG
SubCalls
ResetG
Jumps
ResetG
Swaps
ResetG
Params gi
ResetG
Erased
StaticArr
StaticArr
arr(1) = 4: arr(2) = 5: arr(3) = 6
ArrParam arr()
Print arr(1); arr(2); arr(3)
ResetG
CondCalls
Handler
SYSTEM
h:
Print "err"; Err; "line"; _ErrorLine
If fixup = 1 Then gi = 2: fixup = 0
If fixup = 2 Then ReDim d(1 To 2) As Long: d(1) = 77: d(2) = 88: fixup = 0
Resume Next
Data 3,1

Sub ResetG
    Dim k As Integer
    For k = 1 To 5
        g(k) = k * 10
        d(k) = k * 100
    Next k
    For k = 1 To 3
        cs(k).v = k
        cs(k).w = k / 2
    Next k
End Sub

Function Bump% (i As Integer)
    i = i + 1
    Bump% = 1
End Function

Function Shrink% (m As Integer)
    ReDim d(1 To m) As Long
    d(1) = 9
    Shrink% = 0
End Function

Sub ByRefIndex
    Dim i As Integer, x As Long
    i = 1
    x = g(i) + 1
    Print x
    x = g(i) + Bump%(i) + g(i)
    Print x; i
    x = g(i) * 2
    Print x
    x = cs(1).v + g(i)
    i = 2
    x = g(i) + cs(1).v
    Print x
    x = g(i) - 1
    Print x
End Sub

Sub RedimMid
    Dim i As Integer, x As Long
    i = 3
    x = d(i) + 1
    Print x
    x = d(i) + Shrink%(5) + d(i)
    Print x
    x = d(i) * 2
    Print x
    x = d(i) + Shrink%(2) + 1
    Print x
    x = d(i) * 3
    Print x
    ReDim d(1 To 5) As Long
    x = d(i) + 4
    Print x
End Sub

Sub MoveIndex
    gi = gi + 1
End Sub

Sub SubCalls
    Dim x As Long
    gi = 1
    x = g(gi) + 1
    Print x
    MoveIndex
    x = g(gi) + 1
    Print x
    cs(gi).v = cs(gi).v + 5
    MoveIndex
    cs(gi).v = cs(gi).v + 5
    Print cs(1).v; cs(2).v; cs(3).v
End Sub

Sub Jumps
    Dim i As Integer, x As Long, k As Integer
    i = 1
    x = g(i) + 1
    GoSub up
    x = g(i) + 1
    Print x
    For i = 1 To 3
        x = x + g(i)
        x = x + g(i) * 2
    Next i
    Print x; i
    i = 1
    For k = 1 To 2
        x = g(i)
        i = i + 1
        x = x + g(i)
        Print x
    Next k
    Exit Sub
    up:
    i = 4
    Return
End Sub

Sub Swaps
    Dim i As Integer, j As Integer, x As Long, t As Integer
    i = 1: j = 2
    x = g(i) + g(j)
    t = i: i = j: j = t
    x = g(i) * 10 + g(j)
    Print x
    Read i
    x = g(i) + g(j)
    Print x
    Read i
    x = g(i) + g(j)
    Print x
End Sub

Sub Params (p As Integer)
    Dim x As Long
    gi = 1
    x = g(gi) + 1
    p = 3
    x = g(gi) + 1
    Print x; gi
    cs(gi).w = cs(gi).w + 1
    p = 1
    cs(gi).w = cs(gi).w + 1
    Print cs(1).w; cs(3).w
End Sub

Sub Erased
    Dim i As Integer, x As Long
    i = 2
    x = d(i) + 1
    Print x
    Erase d
    x = d(i) + 1
    Print x
    ReDim d(1 To 5) As Long
    x = d(i) + 1
    Print x
End Sub

Sub StaticArr
    Static s(1 To 3) As Integer
    Dim i As Integer, x As Integer
    i = 2
    x = s(i) + 1
    s(i) = x
    x = s(i) * 2
    s(i) = x
    Print s(i)
End Sub

Sub ArrParam (b() As Integer)
    Dim i As Integer, x As Long
    i = 3
    x = b(i) + 1
    b(i) = x
    x = b(i) + 1
    Print x
    i = 1
    x = b(i) + b(i)
    Print x
End Sub

Sub CondCalls
    Dim i As Integer, x As Long, n As Integer
    i = 1
    x = g(i) + 1
    Do While Bump%(i) And n < 3
        x = x + g(i)
        n = n + 1
    Loop
    Print x; i
    i = 1: n = 0
    Do
        x = x + g(i)
        n = n + 1
    Loop Until Bump%(i) And n >= 3
    Print x; i
    i = 1
    x = g(i)
    If x = 0 Then
        Print "no"
    ElseIf Bump%(i) Then
        x = g(i) + 1
    End If
    Print x
    i = 1
    x = g(i)
    Select Case x
        Case Is < Bump%(i): x = g(i) + 2
        Case Else: x = g(i) + 3
    End Select
    Print x
    i = 1
    x = g(i)
    For n = Bump%(i) To 2
        x = x + g(i)
    Next n
    Print x
    i = 1
    x = g(i)
    Select Case Bump%(i) + g(i)
        Case Else: x = g(i) + 4
    End Select
    Print x
End Sub

Sub Handler
    Dim x As Long, y As Long, j As Integer, k As Integer
    j = 9
    gi = 1
    x = g(gi) + 1
    fixup = 1
    x = g(gi) + cs(j).v
    y = g(gi) + 1
    Print x; y
    gi = 1
    x = d(gi) + 1
    fixup = 2
    x = d(gi) + cs(j).v
    y = d(gi) + 1
    Print x; y
    gi = 2
    x = d(gi) + 1
    Print x
    gi = 1
    x = g(gi) + 1
    fixup = 1
    If g(gi) + cs(j).v > 1000 Then y = g(gi) + 1
    Print x; y
    gi = 1
    x = g(gi) + 1
    fixup = 1
    For k = g(gi) To cs(j).v
        y = g(gi) + 2
    Next k
    Print x; y; k
    gi = 1
    x = g(gi) + 1
    fixup = 1
    Select Case g(gi) + cs(j).v
        Case Else: y = g(gi) + 3
    End Select
    Print x; y
End Sub
