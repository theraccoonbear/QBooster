' expect: conformance/errors/builtin_name_get_sin.bas:4: error: Incorrect number of arguments - Reference: SIN(radian_angle!)
$CONSOLE:ONLY
OPEN "x" FOR BINARY AS #1
GET #1, , SIN
SYSTEM
