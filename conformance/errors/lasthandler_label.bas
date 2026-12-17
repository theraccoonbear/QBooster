' expect: conformance/errors/lasthandler_label.bas:3: error: No label allowed after _LASTHANDLER
$CONSOLE:ONLY
ON ERROR GOTO _LASTHANDLER h1
SYSTEM
h1:
RESUME NEXT
