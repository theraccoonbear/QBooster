' Probes TYPE variables and TYPE fields passed by reference to SUB and FUNCTION, including nested and array-element fields
$CONSOLE:ONLY
Type Coord
    x As Single
    y As Single
End Type
Type Ent
    id As Integer
    pos As Coord
    hp(1 To 2) As Integer
    name As String
End Type
Dim e As Ent
Dim es(1 To 3) As Ent
e.id = 1: e.pos.x = 1.5: e.name = "n"
IncI e.id
IncS e.pos.x
Print e.id; e.pos.x
MoveC e.pos
Print e.pos.x; e.pos.y
Heal e
Print e.hp(1); e.hp(2); "["; e.name; "]"
Heal es(2)
IncI es(3).id
IncI es(2).hp(2)
IncS es(1).pos.y
Print es(2).hp(1); es(2).hp(2); "["; es(2).name; "]"; es(3).id; es(1).pos.y
Print Describe$(e)
Print Hp1%(es(2))
SYSTEM

Sub IncI (v As Integer)
    v = v + 1
End Sub

Sub IncS (v As Single)
    v = v + 0.5
End Sub

Sub MoveC (c As Coord)
    c.x = c.x + 10
    c.y = c.y - 10
End Sub

Sub Heal (t As Ent)
    t.hp(1) = 100
    t.hp(2) = t.hp(2) + 50
    t.name = t.name + "!"
End Sub

Function Describe$ (t As Ent)
    Describe$ = Str$(t.id) + " " + t.name + Str$(t.pos.x) + Str$(UBound(t.hp))
End Function

Function Hp1% (t As Ent)
    Hp1% = t.hp(1)
End Function
