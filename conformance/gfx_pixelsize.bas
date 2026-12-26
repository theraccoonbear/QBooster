' _PIXELSIZE: 0 for text images (the console, SCREEN 0 pages, _NEWIMAGE mode 0), 1 for every palette mode, 4 for 32-bit; without a handle the destination's; a page number; an invalid handle (error 258)
$CONSOLE:ONLY
ON ERROR GOTO handler
PRINT "console"; _PIXELSIZE; _PIXELSIZE(_CONSOLE); "page 0"; _PIXELSIZE(0)
FOR i = 1 TO 11
    READ m
    h& = _NEWIMAGE(4, 4, m)
    PRINT m; _PIXELSIZE(h&);
    _FREEIMAGE h&
NEXT
PRINT
h& = _NEWIMAGE(4, 4, 32)
_DEST h&
p = _PIXELSIZE
_DEST _CONSOLE
PRINT "dest 32:"; p
PRINT "invalid"
p = _PIXELSIZE(-999)
SCREEN 12
p = _PIXELSIZE(0)
_DEST _CONSOLE
PRINT "SCREEN 12 page 0:"; p
SYSTEM

DATA 0,1,2,7,8,9,10,11,12,13,256

handler:
_DEST _CONSOLE
PRINT "error"; ERR
RESUME NEXT
