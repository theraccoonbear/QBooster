' expect: conformance/errors/shared_as_list_suffix.bas:7: error: Cannot use type symbol with SHARED AS type variable-list (&)
$CONSOLE:ONLY
DIM x&
S
SYSTEM
SUB S
    SHARED AS LONG x&
END SUB
