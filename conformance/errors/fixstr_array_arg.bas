' expect: conformance/errors/fixstr_array_arg.bas:4: error: Incorrect array type passed to sub
$CONSOLE:ONLY
DIM a(2) AS STRING * 4
S a()
SYSTEM
SUB S (x() AS STRING)
END SUB
