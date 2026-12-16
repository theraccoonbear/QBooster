' COLOR with a single palette index on a 32-bit image (SSS's polygon dump writes COLOR 14 and COLOR 15 without an image): the colour read back by _DEFAULTCOLOR and the pixel PSET writes with it
$CONSOLE:ONLY
DIM img AS LONG, i AS INTEGER
img = _NEWIMAGE(4, 4, 32)
FOR i = 0 TO 16 STEP 2
    _DEST img
    COLOR i
    PSET (1, 1)
    _SOURCE img
    _DEST _CONSOLE
    PRINT i; HEX$(_DEFAULTCOLOR(img)); " "; HEX$(_BACKGROUNDCOLOR(img)); " "; HEX$(POINT(1, 1))
NEXT i
_DEST img
COLOR 14, 1
_DEST _CONSOLE
PRINT HEX$(_DEFAULTCOLOR(img)); " "; HEX$(_BACKGROUNDCOLOR(img))
SYSTEM
