' _PUTIMAGE onto handle 0 when the screen is a 32-bit image (SSS presents each frame so): whole image, shifted and clipped rectangle, stretch from a smaller and a larger image, the saved copy put back onto the back buffer; _WIDTH(0), _HEIGHT(0), _DEST 0, _SOURCE 0, and _FONT, _PRINTSTRING and LINE on the screen page
' window
$CONSOLE
$SCREENHIDE
DIM back AS LONG, saved AS LONG, small AS LONG, big AS LONG, w AS LONG, h AS LONG, x AS LONG, y AS LONG, f0 AS LONG, f1 AS LONG, f2 AS LONG

SUB Dump (title AS STRING)
    DIM x AS LONG, y AS LONG, s AS STRING, c AS _UNSIGNED LONG
    _SOURCE 0
    _DEST _CONSOLE
    PRINT title
    FOR y = 0 TO _HEIGHT(0) - 1
        s = ""
        FOR x = 0 TO _WIDTH(0) - 1
            c = POINT(x, y)
            IF c = 0 THEN s = s + " ......" ELSE s = s + " " + RIGHT$("00000" + HEX$(c AND &HFFFFFF~&), 6)
        NEXT x
        PRINT s
    NEXT y
END SUB

SCREEN _NEWIMAGE(8, 6, 32)
back = _NEWIMAGE(8, 6, 32)
small = _NEWIMAGE(2, 2, 32)
big = _NEWIMAGE(16, 12, 32)
_DEST back
FOR y = 0 TO 5: FOR x = 0 TO 7: PSET (x, y), _RGB32(x * 30, y * 40, 100 + x + y): NEXT x: NEXT y
_DEST small
PSET (0, 0), _RGB32(255, 0, 0): PSET (1, 0), _RGB32(0, 255, 0): PSET (0, 1), _RGB32(0, 0, 255): PSET (1, 1), _RGB32(255, 255, 0)
_DEST big
FOR y = 0 TO 11: FOR x = 0 TO 15: PSET (x, y), _RGB32(x * 15, y * 20, 7): NEXT x: NEXT y
saved = _COPYIMAGE(back)

_DEST 0
w = _WIDTH(0): h = _HEIGHT(0)
_PUTIMAGE , back, 0
Dump "whole: , back, 0"

_DEST 0
LINE (0, 0)-(w - 1, h - 1), _RGB32(0, 0, 0), BF
_PUTIMAGE (2, -1)-(w - 1 + 2, h - 1 - 1), back, 0
Dump "shifted and clipped: (2,-1)-(w+1,h-2), back, 0"

_DEST 0
_PUTIMAGE (0, 0)-(w - 1, h - 1), small, 0
Dump "stretched up: (0,0)-(w-1,h-1), small, 0"

_DEST 0
_PUTIMAGE , big, 0
Dump "stretched down: , big, 0"

_DEST back
LINE (0, 0)-(7, 5), _RGB32(9, 9, 9), BF
_PUTIMAGE (0, 0), saved, back
_DEST 0
_PUTIMAGE , back, 0
Dump "saved copy put back: (0,0), saved, back then , back, 0"

_DEST 0
_PUTIMAGE (1, 1), small, 0
_PUTIMAGE (6, 4), small, 0
Dump "point form: (x,y), small, 0"

_DEST 0
f0 = _FONT
_FONT 8
f1 = _FONT
COLOR _RGB32(250, 250, 250), _RGB32(0, 0, 200)
LINE (0, 0)-(w - 1, h - 1), _RGB32(0, 0, 0), BF
_PRINTSTRING (0, 0), "A"
_FONT f0
f2 = _FONT
Dump "printstring on the screen page, font 8"
_DEST _CONSOLE
PRINT f0; f1; f2; w; h; _WIDTH(0); _HEIGHT(0); _WIDTH(back); _HEIGHT(big)
SYSTEM
