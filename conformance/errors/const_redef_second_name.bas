' expect: conformance/errors/const_redef_second_name.bas:4: error: CONST 'A' is already defined with a different value
$CONSOLE:ONLY
CONST A = 5, B = 1
CONST B = 1, A = 6
