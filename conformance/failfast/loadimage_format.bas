' expect: qbrt: not implemented: _LOADIMAGE of an image format other than PNG
$CONSOLE:ONLY
DIM i AS LONG
i = _LOADIMAGE("BM" + STRING$(60, 0), 32, "memory")
