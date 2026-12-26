' _LOADFONT results that need no font file (an empty name, a missing file, a bad size, the optional arguments) and _FREEFONT of handles that are not loaded fonts
$CONSOLE:ONLY
DIM er AS LONG, f AS LONG, h AS LONG
ON ERROR GOTO e
er = 0: f = _LOADFONT("", 16): PRINT "empty"; f; er
er = 0: f = _LOADFONT("", 0): PRINT "empty, size 0"; f; er
er = 0: f = _LOADFONT("no_such_font_file.ttf", 16): PRINT "missing"; f; er
er = 0: f = _LOADFONT("no_such_font_file.ttf", 16, "MONOSPACE"): PRINT "missing monospace"; f; er
er = 0: f = _LOADFONT("no_such_font_file.ttf", 16, "monospace,dontblend,unicode,automono"): PRINT "missing flags"; f; er
er = 0: f = _LOADFONT("no_such_font_file.ttf", 16, , 1): PRINT "missing index"; f; er
er = 0: f = _LOADFONT("no_such_font_file.ttf", 16, "MONOSPACE", 2): PRINT "missing flags index"; f; er
er = 0: f = _LOADFONT("no_such_font_file.ttf", 0): PRINT "size 0"; f; er
er = 0: f = _LOADFONT("no_such_font_file.ttf", -5, "MONOSPACE"): PRINT "size -5"; f; er
er = 0: f = _LOADFONT("no_such_font_file.ttf", 0.4): PRINT "size 0.4"; f; er
er = 0: f = _LOADFONT("no_such_font_file.ttf", 0.6): PRINT "size 0.6"; f; er
er = 0: f = _LOADFONT(".", 16): PRINT "directory"; f; er
er = 0: f = _LOADFONT("no_such_font_file.ttf" + CHR$(0) + "x", 16): PRINT "nul"; f; er
er = 0: h = 5: f = _LOADFONT("no_such_font_file.ttf", h * 3): PRINT "expr size"; f; er
OPEN "loadfont_empty.ttf" FOR OUTPUT AS #1
CLOSE #1
er = 0: f = _LOADFONT("loadfont_empty.ttf", 16): PRINT "empty file"; f; er
KILL "loadfont_empty.ttf"
FOR h = -2 TO 60
    er = 0
    _FREEFONT h
    IF er <> 258 THEN PRINT "_FREEFONT"; h; er
NEXT
er = 0: _FREEFONT 16: PRINT "free 16"; er
er = 0: _FREEFONT 32: PRINT "free 32"; er
er = 0: _FREEFONT f: PRINT "free result"; er
er = 0: _FREEFONT 1000: PRINT "free 1000"; er
SYSTEM

e:
er = ERR
RESUME NEXT
