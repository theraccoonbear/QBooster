' expect: qbrt: not implemented: CSRLIN on a graphics image
$CONSOLE:ONLY
DIM i AS LONG
i = _NEWIMAGE(8, 8, 32)
_DEST i
x = CSRLIN
