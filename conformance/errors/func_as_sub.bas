' expect: conformance/errors/func_as_sub.bas:3: error: FUNCTION F called as a SUB
$CONSOLE:ONLY
F 1
FUNCTION F (n)
    F = n
END FUNCTION
