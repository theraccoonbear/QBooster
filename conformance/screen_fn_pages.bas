' SCREEN(row, column[, colorflag]) reads _SOURCE: _NEWIMAGE mode 0 images of other sizes, SCREEN pages, a copy, the source changing while _DEST stays, bounds of a small image
$CONSOLE:ONLY
DIM SHARED d AS LONG, im AS LONG, cp AS LONG

SUB Q (r AS INTEGER, c AS INTEGER)
    DIM a AS LONG, b AS LONG
    a = SCREEN(r, c): b = SCREEN(r, c, 1)
    _DEST _CONSOLE
    PRINT r; c; a; b
    _DEST d
END SUB

SCREEN 0, , 1, 0
d = _DEST
PRINT "page one"
_DEST 0
PRINT "page zero"
COLOR 14, 4
_DEST 2
im = _NEWIMAGE(12, 4, 0)
_DEST im
COLOR 10, 2
PRINT "newimage";
COLOR 5, 6
LOCATE 4, 12
PRINT "Q";
d = im
_SOURCE im
Q 1, 1
Q 1, 8
Q 1, 9
Q 4, 12
Q 4, 11
_SOURCE 0
Q 1, 1
Q 1, 6
_SOURCE 1
Q 1, 1
Q 1, 6
cp = _COPYIMAGE(im)
_SOURCE cp
Q 1, 1
Q 4, 12
_DEST cp
CLS
PRINT "copy"
_SOURCE im
Q 1, 1
_SOURCE cp
Q 1, 1
_DEST _CONSOLE
_SOURCE im
PRINT SCREEN(1, 12); SCREEN(2, 12); SCREEN(4, 1)
SYSTEM
