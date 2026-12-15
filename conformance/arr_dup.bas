' Probes error 10 (duplicate definition): REDIM of a static array, a DIM with computed bounds run twice, and that DIM again after ERASE
$CONSOLE:ONLY
Dim a(3) As Integer
Dim n As Integer, i As Integer
On Error GoTo h
a(3) = 1
ReDim a(5) As Integer
Print UBound(a); a(3)
n = 2
For i = 1 To 2
    Dim b(n) As Integer
    b(1) = b(1) + i
    Print UBound(b); b(1)
    n = n + 1
Next
Erase b
Dim b(n) As Integer
Print UBound(b); b(1)
SYSTEM

h:
Print "err"; Err
Resume Next
