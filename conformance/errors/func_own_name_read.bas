' expect: conformance/errors/func_own_name_read.bas:8: error: FUNCTION CAT takes 1 argument, got 0
$CONSOLE:ONLY
Print Cat$("a")
SYSTEM

Function Cat$ (s As String)
    Cat$ = "x"
    Cat$ = Cat$ + s
End Function
