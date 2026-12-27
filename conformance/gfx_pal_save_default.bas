' _SAVEIMAGE without a handle on palette screens: it saves the display page (not the active page) through its palette, read back with _LOADIMAGE
$CONSOLE:ONLY
SCREEN 13
PALETTE 3, &H3F0000
PSET (0, 0), 3: PSET (1, 0), 40: PSET (2, 1), 255
SCREEN , , 1, 0
PSET (0, 0), 7: PSET (1, 1), 9
IF _FILEEXISTS("pal_save_default.png") THEN KILL "pal_save_default.png"
_SAVEIMAGE "pal_save_default.png"
back& = _LOADIMAGE("pal_save_default.png", 32)
_DEST _CONSOLE
PRINT "saved"; _WIDTH(back&); _HEIGHT(back&)
show back&
SCREEN 1
PSET (0, 0), 1: PSET (1, 0), 2: PSET (2, 0), 3: PSET (0, 1), 3
_SAVEIMAGE "pal_save_default.png"
back& = _LOADIMAGE("pal_save_default.png", 32)
_DEST _CONSOLE
PRINT "mode 1"; _WIDTH(back&); _HEIGHT(back&)
show back&
KILL "pal_save_default.png"
SYSTEM

SUB show (h&)
    s& = _SOURCE
    _SOURCE h&
    FOR y = 0 TO 1
        FOR x = 0 TO 3: PRINT " "; HEX$(POINT(x, y));: NEXT
        PRINT
    NEXT
    _SOURCE s&
END SUB
