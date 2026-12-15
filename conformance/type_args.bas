' Probes TYPE elements as SUB/FUNCTION arguments: same-type element by reference, in parentheses or of another type as a copy, a STRING element by reference even in parentheses, array and nested elements, a TYPE parameter passed on to another SUB
$CONSOLE:ONLY
Type Inner
    k As Long
    z(1 To 2) As String
End Type
Type Pt
    a As Integer
    s As String
    v(1 To 2) As Single
    in As Inner
End Type
Dim e As Pt, ps(1 To 2) As Pt
e.s = "x"
Bump (e.s)
Print e.s
Bump e.s
Print e.s
BumpI (e.a)
Print e.a
BumpI e.a
Print e.a
BumpL e.a
Print e.a
BumpS e.v(1)
BumpS (e.v(2))
Print e.v(1); e.v(2)
BumpL e.in.k
Bump e.in.z(2)
Print e.in.k; e.in.z(2)
Pass e
Print e.a; e.in.k; e.s
Pass ps(2)
Print ps(2).a; ps(2).in.k; ps(2).s; ps(1).a
PassIn ps(1).in
Print ps(1).in.k; ps(1).in.z(1)
Print Twice%(e.a); Twice%(e.v(1)); Len(Wrap$(e.s)); Wrap$(ps(2).in.z(2))
SYSTEM

Sub Bump (t As String)
    t = t + "!"
End Sub

Sub BumpI (t As Integer)
    t = t + 1
End Sub

Sub BumpS (t As Single)
    t = t + 1.5
End Sub

Sub BumpL (t As Long)
    t = t + 1
End Sub

Sub Pass (p As Pt)
    BumpI p.a
    PassIn p.in
    Bump p.s
End Sub

Sub PassIn (q As Inner)
    q.k = q.k + 100
    q.z(1) = q.z(1) + "z"
End Sub

Function Twice% (n As Integer)
    n = n * 2
    Twice% = n
End Function

Function Wrap$ (s As String)
    Wrap$ = "(" + s + ")"
End Function
