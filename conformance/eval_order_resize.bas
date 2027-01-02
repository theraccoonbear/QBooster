' The order in which qb64pe evaluates two _RESIZE in one expression or argument list: the first one read takes the event (docs/adr/1129-operand-evaluation-order.md)
' window
$CONSOLE
$RESIZE:ON
DIM i AS LONG
SCREEN _NEWIMAGE(320, 200, 32): _DEST _CONSOLE: _DELAY 0.8
two _RESIZE, _RESIZE
SCREEN _NEWIMAGE(400, 200, 32): _DEST _CONSOLE: _DELAY 0.8
i = _RESIZE * 10 + _RESIZE: PRINT i
SCREEN _NEWIMAGE(320, 200, 32): _DEST _CONSOLE: _DELAY 0.8
i = _RESIZE - _RESIZE * 10: PRINT i
SYSTEM
SUB two (a AS LONG, b AS LONG)
    PRINT a; b
END SUB
