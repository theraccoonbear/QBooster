' expect: conformance/errors/newhandler_zero.bas:3: error: Zero not allowed after _NEWHANDLER
$CONSOLE:ONLY
ON ERROR GOTO _NEWHANDLER 0
SYSTEM
h1:
RESUME NEXT
