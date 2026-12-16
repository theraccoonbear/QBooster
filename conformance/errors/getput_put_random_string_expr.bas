' expect: conformance/errors/getput_put_random_string_expr.bas:5: error: PUT needs a variable or array element
$CONSOLE:ONLY
OPEN "x" FOR RANDOM AS #1
a$ = "x"
PUT #1, , a$ + "y"
