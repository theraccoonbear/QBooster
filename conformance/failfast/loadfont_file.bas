' expect: qbrt: not implemented: _LOADFONT of a readable font file (font rendering, #336)
$CONSOLE:ONLY
DIM f AS LONG
OPEN "loadfont_file.ttf" FOR OUTPUT AS #1
PRINT #1, "not a font"
CLOSE #1
PRINT "before"
f = _LOADFONT("loadfont_file.ttf", 16)
PRINT "after"; f
