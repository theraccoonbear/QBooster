' expect: conformance/errors/const_redef_empty_string.bas:4: error: CONST 'A' is already defined with a different value
$CONSOLE:ONLY
CONST A = 5
CONST A = ""
