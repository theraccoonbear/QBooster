' SCREEN 0 after each graphics mode: the text size and font it takes from the previous screen, eight text pages, the same mode again changing nothing, a custom screen image surviving a mode change, errors of the page arguments on text pages
$CONSOLE:ONLY
DIM SHARED k AS INTEGER, m AS INTEGER, saved AS LONG, a AS LONG
DIM modes(8) AS INTEGER

SUB Show (title AS STRING)
    DIM v AS LONG, p AS LONG
    v = _DISPLAY
    p = 0
    IF NOT (_HEIGHT(v) = 350 AND _DEFAULTCOLOR(v) = 3) THEN p = _PALETTECOLOR(1, v)
    _DEST _CONSOLE
    PRINT title; _WIDTH(v); _HEIGHT(v); _FONT(v); _DEFAULTCOLOR(v); _BACKGROUNDCOLOR(v); v = _DEST; v = _SOURCE; p
END SUB

ON ERROR GOTO handler
modes(0) = 1: modes(1) = 2: modes(2) = 7: modes(3) = 8: modes(4) = 9: modes(5) = 10: modes(6) = 11: modes(7) = 12: modes(8) = 13
SCREEN 0
Show "start"
FOR k = 0 TO 8
    m = modes(k)
    SCREEN m
    Show "mode" + STR$(m)
    SCREEN 0
    Show "text"
    SCREEN 0
    Show "text again"
NEXT k
SCREEN 0, , 3, 5
Show "pages 3 5"
SCREEN 0, , 9, 9
Show "pages 9 9"
SCREEN 0, , 0, 0
SCREEN 12
SCREEN 0
Show "from 12"
SCREEN 9
SCREEN 0
Show "from 9"
a = _NEWIMAGE(200, 100, 256)
SCREEN a
Show "custom"
SCREEN 0
PRINT "image kept"; _WIDTH(a); _HEIGHT(a)
a = _NEWIMAGE(160, 80, 32)
SCREEN a
Show "custom 32"
SCREEN 13
SCREEN 0
PRINT "image kept"; _WIDTH(a); _HEIGHT(a)
_FREEIMAGE a
SCREEN a
PRINT "done"
SYSTEM

handler:
saved = _DEST
_DEST _CONSOLE
PRINT "error"; ERR
_DEST saved
RESUME NEXT
