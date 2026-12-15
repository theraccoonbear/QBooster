' Probes TYPE variables and arrays across scopes: DIM SHARED scalars and arrays used in SUBs, REDIM SHARED, a local TYPE re-initialised per call, a local array of a TYPE, a whole array of a TYPE as a parameter, ERASE of static and dynamic TYPE arrays
$CONSOLE:ONLY
Type Item
    id As Integer
    tag As String
    w(0 To 1) As Single
End Type
Type Bag
    it As Item
    count As Long
End Type
Dim Shared player As Item
Dim Shared bags(1 To 2) As Bag
ReDim Shared pool(0 To 1) As Item
Dim st(1 To 2) As Item
Dim i As Integer
player.id = 1: player.tag = "hero"
Setup
Print player.id; player.tag; bags(2).it.tag; bags(2).count; bags(1).it.w(1)
For i = 1 To 2
    Fresh i
Next
LocalArr
LocalArr
pool(1).tag = "p1"
ReDim pool(1 To 3) As Item
Print LBound(pool); UBound(pool); "["; pool(1).tag; "]"
pool(3).tag = "p3": pool(3).w(0) = 1.25
Print Total!(pool()); Tags$(pool())
st(1).tag = "s": st(2).id = 4: st(2).w(1) = 2
Erase st
Print st(2).id; "["; st(1).tag; "]"; st(2).w(1); UBound(st)
Erase pool
ReDim pool(5 To 5) As Item
Print pool(5).id; "["; pool(5).tag; "]"; LBound(pool)
SYSTEM

Sub Setup
    player.id = player.id + 10
    player.tag = player.tag + "!"
    bags(2).it = player
    bags(2).count = 70000
    bags(1).it.w(1) = 0.5
End Sub

Sub Fresh (n As Integer)
    Dim t As Item
    Print "fresh"; t.id; "["; t.tag; "]"; t.w(0)
    t.id = n: t.tag = "t" + LTrim$(Str$(n)): t.w(0) = n / 2
    Print t.id; t.tag; t.w(0)
End Sub

Sub LocalArr
    Dim a(1 To 2) As Bag
    Print "["; a(2).it.tag; "]"; a(1).count
    a(2).it.tag = "x": a(1).count = 9
    Print a(2).it.tag; a(1).count
End Sub

Function Total! (arr() As Item)
    Dim k As Integer, s As Single
    For k = LBound(arr) To UBound(arr)
        s = s + arr(k).w(0) + arr(k).id
    Next
    arr(LBound(arr)).id = 100
    Total! = s
End Function

Function Tags$ (arr() As Item)
    Dim k As Integer, r As String
    For k = LBound(arr) To UBound(arr)
        r = r + "<" + arr(k).tag + ">" + Str$(arr(k).id)
    Next
    Tags$ = r
End Function
