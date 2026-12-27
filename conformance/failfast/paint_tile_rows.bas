' expect: qbrt: not implemented: PAINT with a tile pattern of more than 64 rows
$CONSOLE:ONLY
i& = _NEWIMAGE(8, 8, 32)
_DEST i&
PAINT (1, 1), STRING$(257, "a")
