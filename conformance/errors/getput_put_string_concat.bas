' expect: conformance/errors/getput_put_string_concat.bas:5: error: PUT needs a variable or array element
$CONSOLE:ONLY
OPEN "x" FOR BINARY AS #1
a$ = "x": b$ = "y"
PUT #1, , a$ + b$
