' expect: conformance/errors/param_dup_defstr.bas:5: error: Name already in use (N)
$CONSOLE:ONLY
DEFSTR A-Z
SYSTEM
SUB g (n, n$)
END SUB
