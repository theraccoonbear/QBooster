' expect: conformance/errors/getput_put_string_const.bas:5: error: PUT needs a variable or array element
$CONSOLE:ONLY
OPEN "x" FOR BINARY AS #1
CONST c$ = "abc"
PUT #1, , c$
