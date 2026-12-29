' expect: conformance/errors/static_array_shared_type.bas:9: error: array 'G' is already defined
' qb64pe: Name already in use (g)
$CONSOLE:ONLY
REDIM SHARED g(3) AS LONG
CALL k
SYSTEM
SUB k
    STATIC g() AS LONG
    STATIC g() AS INTEGER
END SUB
