' expect: conformance/errors/getput_get_string_concat.bas:5: error: unexpected '+'
$CONSOLE:ONLY
OPEN "x" FOR BINARY AS #1
a$ = "xy"
GET #1, , a$ + "z"
