' expect: conformance/errors/fixstr_array_arg.bas:4: error: type mismatch: argument 1 of S needs an array of STRING
$CONSOLE:ONLY
DIM a(2) AS STRING * 4
S a()
SYSTEM
SUB S (x() AS STRING)
END SUB
