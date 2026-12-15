' expect: conformance/errors/open_mode.bas:3: error: OPEN mode 'RANDOM' is not supported (INPUT, OUTPUT, APPEND or BINARY)
$CONSOLE:ONLY
OPEN "x" FOR RANDOM AS #1
