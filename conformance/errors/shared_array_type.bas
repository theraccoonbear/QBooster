' expect: conformance/errors/shared_array_type.bas:8: error: Array 'A' not defined
$CONSOLE:ONLY
DIM a(3) AS LONG
a(1) = 7
S
SYSTEM
SUB S
    SHARED a() AS INTEGER
END SUB
