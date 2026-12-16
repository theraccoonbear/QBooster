' expect: conformance/errors/const_redef_string.bas:4: error: CONST 'A' is already defined with a different value
$CONSOLE:ONLY
CONST A$ = "x"
CONST A$ = "y"
