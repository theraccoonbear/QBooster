' Probes arrays of TYPEs: arr(i).field, arr(i).sub(j).x, UBOUND of an array field via an array element and via a scalar, REDIM of a TYPE array
$CONSOLE:ONLY
Type Coord
    x As Single
    y As Single
End Type
Type Mesh
    verts(1 To 6) As Coord
    vCount As Integer
    tag As String
End Type
Type Pt
    a As Integer
    b As Long
End Type
Dim ms(1 To 3) As Mesh
Dim one As Mesh
Dim pts(0 To 2) As Pt
ReDim dyn(1 To 2) As Pt
Dim i As Integer, j As Integer
Print ms(1).vCount; ms(2).verts(3).x; "["; ms(3).tag; "]"
For i = 1 To 3
    ms(i).vCount = i
    ms(i).tag = "m" + LTrim$(Str$(i))
    For j = 1 To 6
        ms(i).verts(j).x = i * 10 + j
        ms(i).verts(j).y = -j
    Next
Next
Print ms(2).verts(3).x; ms(2).verts(3).y; ms(3).verts(6).x; ms(1).tag; ms(3).tag
Print UBound(ms); UBound(ms(2).verts); LBound(ms(2).verts)
Print UBound(one.verts)
If ms(1).vCount < UBound(ms(1).verts) Then Print "room"
one = ms(2)
ms(2).verts(1).x = 0
Print one.verts(1).x; ms(2).verts(1).x; one.tag
ms(3) = ms(1)
Print ms(3).tag; ms(3).vCount; ms(3).verts(2).x
pts(1).a = 3: pts(1).b = 70000
pts(2) = pts(1)
Print pts(0).a; pts(1).a; pts(2).b
dyn(2).a = 5
Print dyn(2).a; dyn(1).a
ReDim dyn(1 To 4) As Pt
Print UBound(dyn); dyn(2).a
SYSTEM
