' expect: conformance/errors/getput_put_string_user_function.bas:4: error: PUT needs a variable or array element
$CONSOLE:ONLY
OPEN "x" FOR BINARY AS #1
PUT #1, , f$
FUNCTION f$
    f$ = "abc"
END FUNCTION
