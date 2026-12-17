' expect: qbrt: not implemented: POS on a graphics image
$CONSOLE:ONLY
DIM i AS LONG
i = _NEWIMAGE(8, 8, 32)
_DEST i
x = POS(0)
