' expect: qbrt: not implemented: TAB on an image narrower than one character
$CONSOLE:ONLY
DIM i AS LONG, s AS STRING
i = _NEWIMAGE(7, 8, 32)
_DEST i
s = TAB(3)
