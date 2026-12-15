' expect: qbrt: not implemented: _SAVEIMAGE to a format other than PNG
$CONSOLE:ONLY
DIM i AS LONG
i = _NEWIMAGE(4, 4, 32)
_SAVEIMAGE "x.bmp", i
