' expect: conformance/errors/getput_get_string_literal.bas:4: error: expected a variable, found string literal
$CONSOLE:ONLY
OPEN "x" FOR BINARY AS #1
GET #1, , "abc"
