' A failing _ASSERT inside a SUB ends the program there
' fatal: _ASSERT failed (check console for description)
$CONSOLE:ONLY
$ASSERTS
PRINT "before"
check 2
check -1
PRINT "not reached"
SYSTEM

SUB check (n)
    _ASSERT n >= 0, "negative:" + STR$(n)
    PRINT "checked"; n
END SUB
