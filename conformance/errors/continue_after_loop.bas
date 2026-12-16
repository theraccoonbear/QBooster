' expect: conformance/errors/continue_after_loop.bas:6: error: _CONTINUE outside DO..LOOP/FOR..NEXT/WHILE..WEND block
$CONSOLE:ONLY
DIM i AS INTEGER
FOR i = 1 TO 2
NEXT
_Continue
