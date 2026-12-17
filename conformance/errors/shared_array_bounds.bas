' expect: conformance/errors/shared_array_bounds.bas:7: error: Expected ()
$CONSOLE:ONLY
DIM a(3)
S
SYSTEM
SUB S
    SHARED a(3)
END SUB
