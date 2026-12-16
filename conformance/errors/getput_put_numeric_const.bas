' expect: conformance/errors/getput_put_numeric_const.bas:5: error: PUT needs a variable or array element
$CONSOLE:ONLY
OPEN "x" FOR BINARY AS #1
CONST k = 5
PUT #1, , k
