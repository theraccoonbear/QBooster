' Probes out-of-bounds array access with $CHECKING:ON, trapped with ON ERROR and reported via ERR
$CONSOLE:ONLY
$Checking:On
Dim a(1 To 3) As Integer
Dim m(0 To 1, 0 To 1) As Integer
ReDim d(2 To 4) As Long
Dim i As Integer
On Error GoTo h
i = 4
a(i) = 1
Print "after high"
i = 0
a(i) = 1
Print "after low"
m(2, 0) = 1
Print "after dim1"
m(0, -1) = 1
Print "after dim2"
i = d(1)
Print "after dyn low"
d(5) = 1
Print "after dyn high"
a(3) = 7
Print a(3)
SYSTEM

h:
Print "err"; Err
Resume Next
