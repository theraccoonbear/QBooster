' probes: a line-initial NAME: is a call when NAME is a SUB taking no arguments, a label when a GOTO/GOSUB/RESTORE names it
$CONSOLE:ONLY
Dim n As Integer
PRINT "1"
Plain:
PRINT "2"
Plain :
Plain : PRINT "3"
Plain: PRINT "4"
Plain:PRINT "5"
Plain : Plain
Plain
Parens:
Stat:
Later:
PRINT "6"
Jumped
' Target is named by a GOTO, so it is a label, and the bare name still calls the SUB
n = 0
GOTO Target
PRINT "skipped"
Target:
n = n + 1
PRINT "target"; n
Target
IF n < 2 THEN GOTO Target
' named by GOSUB
GOSUB Sub2
PRINT "back"
' named by RESTORE: a label, the DATA after it is read
RESTORE Dat
READ n
PRINT "data"; n
' the SUB takes an argument, so the name is a label even without a GOTO
WithArg:
PRINT "arg label"
WithArg 7
' a FUNCTION name is not a SUB: the label is a label
PRINT "7"
FuncName:
PRINT "func label"
SYSTEM

Sub2:
PRINT "gosub label"
RETURN
Dat:
DATA 42

Sub Plain
    PRINT "plain"
End Sub

Sub Parens ()
    PRINT "parens"
End Sub

Sub Stat Static
    PRINT "stat"
End Sub

Sub Later
    PRINT "later"
End Sub

Sub Jumped
    PRINT "jumped"
End Sub

Sub Target
    PRINT "target sub"
End Sub

Sub Sub2
    PRINT "sub2 sub"
End Sub

Sub Dat
    PRINT "dat sub"
End Sub

Sub WithArg (a As Integer)
    PRINT "witharg"; a
End Sub

Function FuncName
    FuncName = 1
End Function
