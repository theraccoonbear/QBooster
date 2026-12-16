' expect: conformance/errors/const_redef_float_double.bas:4: error: CONST 'A' is already defined with a different value
$CONSOLE:ONLY
CONST A = 0.1
CONST A = 0.1000000000000001
