' expect: conformance/errors/getput_not_variable.bas:4: error: PUT needs a variable or array element
$CONSOLE:ONLY
OPEN "x" FOR BINARY AS #1
PUT #1, , 5
