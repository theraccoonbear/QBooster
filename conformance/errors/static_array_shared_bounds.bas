' expect: conformance/errors/static_array_shared_bounds.bas:9: error: array 'G' is already defined
' qb64pe: Array already listed as STATIC
$CONSOLE:ONLY
REDIM SHARED g(3) AS LONG
CALL k
SYSTEM
SUB k
    STATIC g() AS LONG
    STATIC g(5) AS LONG
END SUB
