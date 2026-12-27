' expect: conformance/errors/param_dup_local.bas:5: error: name 'N!' is already defined
$CONSOLE:ONLY
SYSTEM
SUB g (n)
    DIM n!
END SUB
