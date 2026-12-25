' Palette images (_NEWIMAGE 256 and 13): handle numbering, size, font, colours, print mode, default palette entries, the initial pixels, a mode taken from a palette _DEST, invalid and unsupported-in-qb64pe modes
$CONSOLE:ONLY
DIM SHARED a AS LONG, b AS LONG, c AS LONG, i AS INTEGER

SUB State (img AS LONG, title AS STRING)
    PRINT title; img; _WIDTH(img); _HEIGHT(img); _BLEND(img); _FONT(img); _PRINTMODE(img); _DEFAULTCOLOR(img); _BACKGROUNDCOLOR(img)
END SUB

SUB Pal (img AS LONG, title AS STRING)
    DIM i AS INTEGER, s AS STRING
    s = ""
    FOR i = 0 TO 255 STEP 15
        s = s + " " + HEX$(_PALETTECOLOR(i, img))
    NEXT i
    PRINT title; s
END SUB

DIM saved AS LONG
ON ERROR GOTO handler

a = _NEWIMAGE(20, 10, 256)
b = _NEWIMAGE(32, 16, 13)
c = _NEWIMAGE(1, 1, 256)
State a, "256"
State b, "13"
State c, "1x1"
Pal a, "pal 256"
Pal b, "pal 13"
PRINT "entries"; HEX$(_PALETTECOLOR(0, a)); " "; HEX$(_PALETTECOLOR(1, a)); " "; HEX$(_PALETTECOLOR(6, a)); " "; HEX$(_PALETTECOLOR(7, a)); " "; HEX$(_PALETTECOLOR(8, a)); " "; HEX$(_PALETTECOLOR(15, a)); " "; HEX$(_PALETTECOLOR(16, a)); " "; HEX$(_PALETTECOLOR(255, a))
_SOURCE a
PRINT "initial"; POINT(0, 0); POINT(19, 9); POINT(7, 3); POINT(20, 0); POINT(0, 10); POINT(-1, 0)
_SOURCE _CONSOLE
_FREEIMAGE b
b = _NEWIMAGE(3, 3, 256)
PRINT "reuse"; b

_DEST a
_FONT 14
COLOR 4, 9
_PRINTMODE _KEEPBACKGROUND
_PALETTECOLOR 3, _RGB32(1, 2, 3)
c = _NEWIMAGE(6, 5)
_DEST _CONSOLE
State c, "inherited"
Pal c, "inherited pal"
PRINT HEX$(_PALETTECOLOR(3, c)); " "; HEX$(_PALETTECOLOR(3, a))
_DEST a
_PALETTECOLOR 3, _RGB32(9, 9, 9), c
_DEST _CONSOLE
PRINT HEX$(_PALETTECOLOR(3, c)); " "; HEX$(_PALETTECOLOR(3, a))
_FREEIMAGE c

PRINT "modes"
c = _NEWIMAGE(2, 2, 3)
c = _NEWIMAGE(2, 2, 14)
c = _NEWIMAGE(2, 2, 255)
c = _NEWIMAGE(0, 2, 256)
c = _NEWIMAGE(2, -1, 13)
PRINT "free"
_FREEIMAGE a
_FREEIMAGE a
PRINT "done"
SYSTEM

handler:
saved = _DEST
_DEST _CONSOLE
PRINT "error"; ERR
_DEST saved
RESUME NEXT
