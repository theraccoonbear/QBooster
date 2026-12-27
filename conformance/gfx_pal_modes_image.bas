' _NEWIMAGE with the legacy palette modes 1, 2, 7 to 12: font, default colour, default palette entries, the invalid modes 3 to 6, 14 and above, initial pixels, the palette of a legacy-mode _DEST taken by _NEWIMAGE without a mode
$CONSOLE:ONLY
DIM SHARED img AS LONG, k AS INTEGER, m AS INTEGER, n AS INTEGER, c AS LONG, saved AS LONG
DIM modes(7) AS INTEGER

SUB Show (title AS STRING, img AS LONG, first AS INTEGER, last AS INTEGER)
    DIM i AS INTEGER, s AS STRING
    s = ""
    FOR i = first TO last
        IF NOT (m = 10 AND i < 4) THEN s = s + " " + HEX$(_PALETTECOLOR(i, img))
    NEXT i
    PRINT title; _WIDTH(img); _HEIGHT(img); _FONT(img); _DEFAULTCOLOR(img); _BACKGROUNDCOLOR(img); _PRINTMODE(img); _BLEND(img); s
END SUB

ON ERROR GOTO handler
modes(0) = 1: modes(1) = 2: modes(2) = 7: modes(3) = 8: modes(4) = 9: modes(5) = 10: modes(6) = 11: modes(7) = 12
FOR k = 0 TO 7
    m = modes(k)
    img = _NEWIMAGE(20, 10, m)
    PRINT "mode"; m; img
    Show "state", img, 0, 3
    Show "entries 4-7", img, 4, 7
    Show "entries 8-15", img, 8, 15
    Show "entries 16-17", img, 16, 17
    _SOURCE img
    PRINT "initial"; POINT(0, 0); POINT(19, 9); POINT(20, 0)
    _SOURCE _CONSOLE
    _DEST img
    c = _NEWIMAGE(6, 5)
    _DEST _CONSOLE
    PRINT "inherits"; c
    Show "copy", c, 0, 3
    _FREEIMAGE c
    _FREEIMAGE img
NEXT k
PRINT "invalid"
FOR n = 3 TO 6
    c = _NEWIMAGE(4, 4, n)
NEXT n
c = _NEWIMAGE(4, 4, 14)
c = _NEWIMAGE(4, 4, 255)
c = _NEWIMAGE(4, 4, 257)
c = _NEWIMAGE(4, 4, -1)
PRINT "done"
SYSTEM

handler:
saved = _DEST
_DEST _CONSOLE
PRINT "error"; ERR
_DEST saved
RESUME NEXT
