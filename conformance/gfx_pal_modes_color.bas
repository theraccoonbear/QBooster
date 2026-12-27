' COLOR and PALETTE on the legacy palette modes 1, 2, 7 to 12: the range of every argument and the error 5 past it, a border argument, what the background sets (the background colour, palette entry 0, the mode 1 palette choice, mode 10 entry 4), the 6-bit PALETTE colours of modes 11 and 12, EGA colours of mode 9, restoring the default palette
$CONSOLE:ONLY
DIM SHARED img AS LONG, k AS INTEGER, m AS INTEGER, i AS INTEGER, saved AS LONG
DIM modes(7) AS INTEGER

SUB St (title AS STRING)
    DIM d AS LONG, s AS STRING, i AS INTEGER
    d = _DEST
    _DEST _CONSOLE
    s = ""
    FOR i = 0 TO 8
        IF NOT (m = 10 AND i < 4) THEN s = s + " " + HEX$(_PALETTECOLOR(i, d))
    NEXT i
    PRINT title; _DEFAULTCOLOR(d); _BACKGROUNDCOLOR(d); s
    _DEST d
END SUB

ON ERROR GOTO handler
modes(0) = 1: modes(1) = 2: modes(2) = 7: modes(3) = 8: modes(4) = 9: modes(5) = 10: modes(6) = 11: modes(7) = 12
FOR k = 0 TO 7
    m = modes(k)
    PRINT "mode"; m
    img = _NEWIMAGE(8, 8, m)
    _DEST img
    St "start"
    FOR i = 0 TO 9
        COLOR i
        St "fg" + STR$(i)
    NEXT i
    FOR i = 0 TO 9
        COLOR , i
        St "bg" + STR$(i)
    NEXT i
    COLOR 20
    COLOR , 16
    COLOR , 64
    COLOR , 255
    COLOR 255
    COLOR 1, 2, 3
    COLOR , , 1
    COLOR -1
    COLOR , -1
    St "after errors"
    COLOR 2, 6
    St "color 2,6"
    PALETTE
    St "restored"
    FOR i = 0 TO 5
        PALETTE i, i * 7
        PALETTE i, i * 9 + 1
    NEXT i
    St "palette attr,col"
    PALETTE 1, &H3F
    PALETTE 2, &H3F00
    PALETTE 3, &H3F0000
    PALETTE 0, &H202020
    St "palette 6-bit"
    PALETTE 16, 3
    PALETTE 15, 63
    PALETTE 1, 64
    PALETTE 1, &H40
    PALETTE 1, 9
    PALETTE 1, 16
    PALETTE 1, &H1000000
    PALETTE 257, 5
    St "palette errors"
    PALETTE
    St "restored again"
    _DEST _CONSOLE
    PRINT "rgb"; _RGB(0, 0, 0, img); _RGB(255, 255, 255, img); _RGB(170, 0, 0, img); _RGB(85, 85, 255, img); _RGB(130, 130, 130, img); _RGBA(0, 170, 170, 0, img)
    _FREEIMAGE img
NEXT k
PRINT "done"
SYSTEM

handler:
saved = _DEST
_DEST _CONSOLE
PRINT "error"; ERR
_DEST saved
RESUME NEXT
