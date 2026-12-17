' expect: conformance/errors/builtin_stem_get.bas:4: error: Name already in use (ERR)
$CONSOLE:ONLY
OPEN "x" FOR BINARY AS #1
GET #1, , ERR%
