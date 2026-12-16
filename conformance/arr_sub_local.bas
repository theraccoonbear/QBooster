' Probes constant-bounds DIM inside a SUB: qb64pe makes it dynamic (REDIM allowed, ERASE frees), unlike a module-level one
$CONSOLE:ONLY
On Error GoTo h
Dyn
SYSTEM
h:
Print "err"; Err
Resume Next
Sub Dyn
    Dim q(3) As Long
    ReDim q(1 To 2) As Long
    Print "dyn"; UBound(q)
    Erase q
    Print UBound(q)
End Sub
