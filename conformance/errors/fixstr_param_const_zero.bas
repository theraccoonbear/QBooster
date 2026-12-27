' expect: conformance/errors/fixstr_param_const_zero.bas:4: error: STRING * out-of-range constant
$CONSOLE:ONLY
CONST N = 0
SUB S (a AS STRING * N)
END SUB
