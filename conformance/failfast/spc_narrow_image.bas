' expect: qbrt: not implemented: SPC on an image narrower than one character
$CONSOLE:ONLY
DIM i AS LONG, s AS STRING
i = _NEWIMAGE(7, 8, 256)
_DEST i
s = SPC(3)
