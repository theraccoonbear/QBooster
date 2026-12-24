' expect: conformance/errors/asc_stmt_string_position.bas:4: error: type mismatch: ASC needs a number, got a string
$CONSOLE:ONLY
DIM s AS STRING
ASC(s, "x") = 65
SYSTEM
