' expect: conformance/errors/const_redef_float_sign.bas:4: error: CONST 'A' is already defined with a different value
$CONSOLE:ONLY
CONST A = -1E30
CONST A = 1E30
