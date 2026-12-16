' expect: conformance/errors/getput_get_numeric_literal.bas:4: error: expected a variable, found '5'
$CONSOLE:ONLY
OPEN "x" FOR BINARY AS #1
GET #1, , 5
