' expect: conformance/errors/fixstr_array_arg_len.bas:6: error: Incorrect array type passed to sub
$CONSOLE:ONLY
DIM b(2) AS STRING * 4
SUB S (x() AS STRING * 3)
END SUB
S b()
SYSTEM
