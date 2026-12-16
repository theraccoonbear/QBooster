' expect: conformance/errors/getput_put_numeric_expr.bas:5: error: PUT needs a variable or array element
$CONSOLE:ONLY
OPEN "x" FOR BINARY AS #1
a = 1
PUT #1, , a * 2
