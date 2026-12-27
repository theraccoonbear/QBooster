' expect: conformance/errors/wave_not_byte.bas:4: error: Expected _BYTE array name
$CONSOLE:ONLY
DIM y(1 TO 8) AS INTEGER
_WAVE 1, y()
SYSTEM
