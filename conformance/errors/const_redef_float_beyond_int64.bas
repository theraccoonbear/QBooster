' expect: conformance/errors/const_redef_float_beyond_int64.bas:4: error: CONST 'A' is already defined with a different value
$CONSOLE:ONLY
CONST A = 1E19
CONST A& = 1E19
