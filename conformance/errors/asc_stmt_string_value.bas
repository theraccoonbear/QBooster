' expect: conformance/errors/asc_stmt_string_value.bas:4: error: type mismatch: ASC needs a number, got a string
$CONSOLE:ONLY
DIM s AS STRING
ASC(s, 1) = "A"
SYSTEM
