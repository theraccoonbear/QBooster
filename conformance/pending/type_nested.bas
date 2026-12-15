' Probes nested TYPEs: a field of TYPE, two levels deep, default init, nested field access and whole-TYPE assignment
$CONSOLE:ONLY
Type Vec
    x As Single
    y As Single
    z As Single
End Type
Type Cam
    pos As Vec
    target As Vec
    fov As Single
End Type
Type Rig
    cam As Cam
    id As Integer
End Type
Dim c As Cam, r As Rig, r2 As Rig
Print c.pos.x; c.pos.y; c.target.z; c.fov
c.pos.x = 1: c.pos.y = 2: c.pos.z = 3
c.target.x = -1: c.target.y = -2: c.target.z = -3
c.fov = 60
Print c.pos.x; c.pos.y; c.pos.z; c.target.x; c.target.y; c.target.z; c.fov
r.cam = c
r.id = 7
Print r.cam.pos.z; r.cam.target.y; r.cam.fov; r.id
r.cam.pos = c.target
Print r.cam.pos.x; r.cam.pos.y; r.cam.pos.z; c.pos.x
r2 = r
r2.cam.fov = 90
Print r.cam.fov; r2.cam.fov; r2.cam.pos.x; r2.id
SYSTEM
