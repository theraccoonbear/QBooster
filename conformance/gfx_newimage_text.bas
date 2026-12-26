' _NEWIMAGE without a mode while _DEST is the console or a text page, and with mode 0: a text image of that many columns and rows with the destination's font, colours and print mode; drawing on it is error 5; _COPYIMAGE and _FREEIMAGE of it
$CONSOLE:ONLY
ON ERROR GOTO handler
a& = _NEWIMAGE(5, 3)
PRINT "console:"; a&; _WIDTH(a&); _HEIGHT(a&); _FONT(a&); _DEFAULTCOLOR(a&); _BACKGROUNDCOLOR(a&); _PIXELSIZE(a&); _PRINTMODE(a&); _BLEND(a&)
b& = _NEWIMAGE(7, 2, 0)
PRINT "mode 0:"; b&; _WIDTH(b&); _HEIGHT(b&); _FONT(b&); _DEFAULTCOLOR(b&); _BACKGROUNDCOLOR(b&); _PIXELSIZE(b&)
_DEST 0
c& = _NEWIMAGE(3, 9)
_DEST _CONSOLE
PRINT "text page:"; c&; _WIDTH(c&); _HEIGHT(c&); _DEFAULTCOLOR(c&); _BACKGROUNDCOLOR(c&)
COLOR 4, 2
f& = _NEWIMAGE(2, 2)
COLOR 7, 0
PRINT "after COLOR on the console:"; _DEFAULTCOLOR(f&); _BACKGROUNDCOLOR(f&); _DEFAULTCOLOR(_CONSOLE)
PRINT "PSET"
_DEST b&
PSET (1, 1), 2
_DEST _CONSOLE
d& = _COPYIMAGE(c&)
PRINT "copy:"; d&; _WIDTH(d&); _HEIGHT(d&); _DEFAULTCOLOR(d&)
_FREEIMAGE a&
_FREEIMAGE b&
e& = _NEWIMAGE(2, 2, 0)
PRINT "after free:"; e&
SYSTEM

handler:
_DEST _CONSOLE
PRINT "error"; ERR
RESUME NEXT
