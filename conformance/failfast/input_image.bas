' expect: qbrt: not implemented: INPUT on a graphics image
$CONSOLE:ONLY
DIM i AS LONG
i = _NEWIMAGE(64, 32, 32)
_DEST i
INPUT a
