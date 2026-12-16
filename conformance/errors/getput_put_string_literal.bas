' expect: conformance/errors/getput_put_string_literal.bas:4: error: PUT needs a variable or array element
$CONSOLE:ONLY
OPEN "x" FOR BINARY AS #1
PUT #1, , "abc"
