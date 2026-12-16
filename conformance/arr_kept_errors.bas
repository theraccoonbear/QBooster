' Probes subscript errors in SUBs and FUNCTIONs that read one element in several statements (kept element addresses, ADR-1220): error 9 in each statement, element 0 read and stored, the order of error 9 against other errors in one statement, IF, SELECT CASE, FOR and DO with a failing element, under ON ERROR with RESUME NEXT
$CONSOLE:ONLY
Type Voice
    amp As Single
    vol As Single
    n As Long
End Type
Dim Shared vs(0 To 3) As Voice
Dim Shared a(1 To 4) As Integer
On Error GoTo h
vs(0).amp = 0.5: vs(0).vol = 2: vs(0).n = 7
vs(1).amp = 1: vs(1).vol = 3: vs(1).n = 11
a(1) = 10: a(2) = 20: a(3) = 30: a(4) = 40
Print "voices"
Voices 1
Voices 9
Voices 1
Print vs(0).amp; vs(0).vol; vs(0).n; vs(1).amp; vs(1).n
Print "reads"
Reads 2, 3
Reads 0, 3
Reads 2, 7
Print a(1); a(2); a(3); a(4)
Print "order"
Order 2
Order 5
Print "conds"
Conds 3
Conds 8
Print "loops"
Loops 2
Loops 6
Print "deferred"
Deferred 1
Deferred 7
SYSTEM
h:
Print "err"; Err; "line"; _ErrorLine
Resume Next

Sub Voices (i As Integer)
    Dim k As Integer
    k = i
    vs(k).amp = vs(k).amp + (vs(k).vol - vs(k).amp) * 0.5
    vs(k).n = vs(k).n + 1
    Print vs(k).amp; vs(k).n
    vs(k).vol = vs(k).vol * 2
    Print vs(k).vol
End Sub

Sub Reads (i As Integer, j As Integer)
    Dim p As Integer, q As Integer, x As Long
    p = i: q = j
    x = a(p) + a(p) * 2 + a(q)
    Print x
    x = a(q) - a(p)
    Print x
    a(q) = a(p) + 1
    Print a(q)
    a(p) = a(q) + 100
    Print a(p)
End Sub

Sub Order (i As Integer)
    Dim k As Integer, x As Long
    k = i
    x = a(k) + 1
    Print x
    x = CVI("z") + a(k)
    Print x
    x = a(k) + CVI("z")
    Print x
    x = a(k) * 3
    Print x
End Sub

Sub Conds (i As Integer)
    Dim k As Integer
    k = i
    If a(k) > 15 Then Print "big"; a(k) Else Print "small"; a(k)
    Select Case a(k)
        Case 30: Print "thirty"
        Case Else: Print "else"; a(k)
    End Select
    If vs(k).n = 0 Then Print "zero n"; vs(k).n
End Sub

Sub Loops (i As Integer)
    Dim k As Integer, j As Integer, c As Integer
    k = i
    For j = 1 To a(k) \ 10
        c = c + a(k)
    Next j
    Print "for"; c
    c = 0
    If k <= 4 Then
        ' an error in a DO WHILE condition enters the body, so only a valid subscript here
        Do While c < a(k)
            c = c + a(k) \ 4 + 1
        Loop
    End If
    Print "do"; c
    c = 0
    Do
        c = c + 7
    Loop Until c >= a(k)
    Print "loop"; c
End Sub

Sub Deferred (i As Integer)
    ' an ELSEIF that can raise an error makes every statement of the SUB test for one
    Dim k As Integer, x As Long
    k = i
    x = a(k) + 1
    If x = -5 Then
        Print "no"
    ElseIf a(1) > 0 Then
        Print "pos"
    End If
    x = a(k) + 2
    x = x + a(k)
    Print x
End Sub
