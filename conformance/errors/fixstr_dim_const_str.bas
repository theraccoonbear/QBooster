' expect: conformance/errors/fixstr_dim_const_str.bas:4: error: Expected STRING * numeric-constant
$CONSOLE:ONLY
CONST N = "abc"
DIM a AS STRING * N
