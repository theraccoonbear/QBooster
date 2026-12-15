' expect: qbrt: not implemented: _PUTIMAGE with the same source and destination
$CONSOLE:ONLY
DIM i AS LONG
i = _NEWIMAGE(8, 8, 32)
_PUTIMAGE (0, 0), i, i
