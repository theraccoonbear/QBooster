' Probes $DYNAMIC and $STATIC (comment and REM forms): under $DYNAMIC a DIM with constant bounds is dynamic (REDIM allowed, ERASE frees, a repeated DIM raises error 10); $STATIC restores static; SUB locals follow source order
$CONSOLE:ONLY
On Error GoTo h
Dim a(5) As Long
Print "a"; LBound(a); UBound(a)
ReDim a(2 To 3) As Long
Print "b"; UBound(a)
Erase a
Print UBound(a)
'$DYNAMIC
Dim b(5) As Long
ReDim b(2 To 3) As Long
Print LBound(b); UBound(b)
Erase b
Print UBound(b)
Dim b(4) As Long
Print LBound(b); UBound(b)
Dim b(4) As Long
Dim Shared sb(3) As Long
Dim ca(1 To 2, 3) As String
ca(2, 3) = "x"
Print UBound(sb); ca(2, 3); UBound(ca, 2)
Erase sb
Print UBound(sb)
Dyn
Stat
Dyn2
'$STATIC
Dim c(5) As Long
ReDim c(2 To 3) As Long
Print UBound(c)
Erase c
Print UBound(c)
Rem $DYNAMIC
Dim d(5) As Long
ReDim d(1 To 2) As Long
Print UBound(d)
'$STATIC
Dim e(5) As Long
ReDim e(1 To 2) As Long
Print UBound(e)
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

'$STATIC
Sub Stat
    Dim q(3) As Long
    ReDim q(1 To 2) As Long
    Print "stat"; UBound(q)
    Erase q
    Print UBound(q)
End Sub

'$DYNAMIC
Sub Dyn2
    Dim q(3) As Long
    ReDim q(1 To 2) As Long
    Print "dyn2"; UBound(q)
End Sub
