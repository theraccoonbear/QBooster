' expect: qbrt: not implemented: PRINT to a graphics image
$CONSOLE:ONLY
DIM i AS LONG
i = _NEWIMAGE(8, 8, 32)
_DEST i
PRINT "x"
