' expect: conformance/errors/continue_arg.bas:5: error: _CONTINUE takes no arguments
$CONSOLE:ONLY
DIM i AS INTEGER
FOR i = 1 TO 2
    _Continue 5
NEXT
