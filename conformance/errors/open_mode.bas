' expect: conformance/errors/open_mode.bas:3: error: OPEN mode 'RANDUM' is not supported (RANDOM, BINARY, INPUT, OUTPUT or APPEND)
$CONSOLE:ONLY
OPEN "x" FOR RANDUM AS #1
