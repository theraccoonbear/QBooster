' expect: qbrt: not implemented: SPC on a graphics image
$CONSOLE:ONLY
DIM i AS LONG, s AS STRING
i = _NEWIMAGE(8, 8, 32)
_DEST i
s = SPC(3)
