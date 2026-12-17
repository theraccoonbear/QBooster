' expect: conformance/errors/negate_string.bas:4: error: type mismatch: _NEGATE needs a number, got a string
$CONSOLE:ONLY
DIM s AS STRING * 3
PRINT _NEGATE s
SYSTEM
