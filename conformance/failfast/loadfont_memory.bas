' expect: qbrt: not implemented: _LOADFONT of a readable font file (font rendering, #336)
$CONSOLE:ONLY
DIM f AS LONG
PRINT "before"; _LOADFONT("", 16, "MEMORY")
f = _LOADFONT("0123456789abcdef", 16, "MEMORY")
PRINT "after"; f
