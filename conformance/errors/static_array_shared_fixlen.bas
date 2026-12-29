' expect: conformance/errors/static_array_shared_fixlen.bas:8: error: array 'G' was declared AS STRING * 4
' qb64pe: Type mismatch, at the REDIM
$CONSOLE:ONLY
REDIM SHARED g(3) AS STRING * 4
CALL one
SUB one
    STATIC g() AS STRING * 5
    REDIM g(9) AS STRING * 5
END SUB
