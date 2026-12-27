' expect: conformance/errors/lset_number_value.bas:3: error: type mismatch: LSET needs a string, got a number
$CONSOLE:ONLY
DIM s AS STRING: s = "a": LSET s = 5
SYSTEM
