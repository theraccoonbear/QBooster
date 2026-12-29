' expect: conformance/errors/static_array_open_bounds.bas:7: error: array 'Q' is already defined
$CONSOLE:ONLY
CALL k
SYSTEM
SUB k
    STATIC q() AS LONG
    STATIC q(3) AS LONG
END SUB
