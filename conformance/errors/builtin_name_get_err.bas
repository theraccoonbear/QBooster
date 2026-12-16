' expect: conformance/errors/builtin_name_get_err.bas:4: error: Expected variable name/array element
$CONSOLE:ONLY
OPEN "x" FOR BINARY AS #1
GET #1, , ERR
SYSTEM
