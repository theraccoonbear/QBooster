' _FONTWIDTH and _FONTHEIGHT: the destination's font without an argument (built-in fonts 8, 9, 14, 15, 16, 17 on the console, a text image and a 32-bit image), and with a handle, where only 8, 14 and 16 are valid (error 258 otherwise)
$CONSOLE:ONLY
DIM er AS LONG, h AS LONG, i AS LONG, t AS LONG, f AS LONG, fw AS LONG, fh AS LONG, ft AS LONG
ON ERROR GOTO e
PRINT "console"; _FONT; _FONTWIDTH; _FONTHEIGHT
_DEST _CONSOLE
PRINT "dest console"; _FONTWIDTH; _FONTHEIGHT
FOR h = -2 TO 40
    er = 0: f = _FONTWIDTH(h)
    PRINT h; f; er;
    er = 0: f = _FONTHEIGHT(h)
    PRINT f; er
NEXT
i = _NEWIMAGE(64, 64, 32)
_DEST i
ft = _FONT: fw = _FONTWIDTH: fh = _FONTHEIGHT
_DEST _CONSOLE
PRINT "image default"; ft; fw; fh
FOR f = 14 TO 17
    er = 0
    _FONT f, i
    _DEST i
    ft = _FONT: fw = _FONTWIDTH: fh = _FONTHEIGHT
    _DEST _CONSOLE
    PRINT "image font"; f; ft; fw; fh; er
NEXT
FOR f = 8 TO 16 STEP 4
    er = 0
    _FONT f, i
    _DEST i
    ft = _FONT: fw = _FONTWIDTH: fh = _FONTHEIGHT
    _DEST _CONSOLE
    PRINT "image font"; f; ft; fw; fh; er
NEXT
t = _NEWIMAGE(80, 25, 0)
_DEST t
ft = _FONT: fw = _FONTWIDTH: fh = _FONTHEIGHT
_DEST _CONSOLE
PRINT "text image"; ft; fw; fh
FOR f = 8 TO 17
    er = 0
    _FONT f, t
    _DEST t
    ft = _FONT: fw = _FONTWIDTH: fh = _FONTHEIGHT
    _DEST _CONSOLE
    PRINT "text font"; f; ft; fw; fh; er
NEXT
PRINT "after"; _FONTWIDTH; _FONTHEIGHT; _FONTWIDTH(16) + _FONTHEIGHT(14) * 2
SYSTEM

e:
er = ERR
RESUME NEXT
