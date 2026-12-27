' expect: conformance/errors/fixstr_param_const_str.bas:4: error: Expected STRING * numeric-constant
$CONSOLE:ONLY
CONST N = "ab"
SUB S (a AS STRING * N)
END SUB
