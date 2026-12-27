' expect: conformance/errors/param_dup_array_as_as.bas:4: error: Name already in use (A)
$CONSOLE:ONLY
SYSTEM
SUB g (a() AS SINGLE, a() AS INTEGER)
END SUB
