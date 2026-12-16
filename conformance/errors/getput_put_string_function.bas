' expect: conformance/errors/getput_put_string_function.bas:5: error: PUT needs a variable or array element
$CONSOLE:ONLY
OPEN "x" FOR BINARY AS #1
a$ = "xy"
PUT #1, , LEFT$(a$, 1)
