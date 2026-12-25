' _COPYIMAGE of palette images: pixels, size, colours and font, the palette copied by value, handle numbering, the mode argument (the image's own mode is accepted, others are error 5), _FREEIMAGE of a copy
$CONSOLE:ONLY
DIM SHARED a AS LONG, b AS LONG, c AS LONG, t AS LONG, i AS INTEGER, m AS LONG, k AS INTEGER

SUB Dump (img AS LONG, title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING, sum AS LONG
    _SOURCE img
    sum = 0
    FOR y = 0 TO _HEIGHT(img) - 1
        s = ""
        FOR x = 0 TO _WIDTH(img) - 1
            s = s + " " + HEX$(POINT(x, y))
            sum = (sum * 31 + POINT(x, y)) AND &HFFFFFF
        NEXT x
        PRINT title; y; s
    NEXT y
    PRINT title; " sum"; sum
    _SOURCE _CONSOLE
END SUB

SUB State (img AS LONG, title AS STRING)
    PRINT title; img; _WIDTH(img); _HEIGHT(img); _BLEND(img); _FONT(img); _PRINTMODE(img); _DEFAULTCOLOR(img); _BACKGROUNDCOLOR(img); HEX$(_PALETTECOLOR(5, img)); " "; HEX$(_PALETTECOLOR(200, img))
END SUB

ON ERROR GOTO handler

FOR k = 0 TO 1
    IF k = 0 THEN m = 256 ELSE m = 13
    PRINT "mode"; m
    a = _NEWIMAGE(5, 3, m)
    _DEST a
    FOR i = 0 TO 14: PSET (i MOD 5, i \ 5), i * 17 + 1: NEXT i
    _FONT 14
    COLOR 77, 88
    _PRINTMODE _KEEPBACKGROUND
    _PALETTECOLOR 5, _RGB32(1, 2, 3)
    _PALETTECOLOR 200, _RGB32(4, 5, 6)
    _DEST _CONSOLE
    b = _COPYIMAGE(a)
    State a, "a"
    State b, "copy"
    Dump b, "copy"
    _DEST b
    PSET (0, 0), 200
    _PALETTECOLOR 5, _RGB32(9, 9, 9)
    _DEST a
    PSET (4, 2), 3
    _DEST _CONSOLE
    PRINT "independent"; HEX$(_PALETTECOLOR(5, a)); " "; HEX$(_PALETTECOLOR(5, b))
    _SOURCE a: t = POINT(0, 0): _SOURCE b: i = POINT(0, 0): _SOURCE _CONSOLE
    PRINT t; i
    _SOURCE a: t = POINT(4, 2): _SOURCE b: i = POINT(4, 2): _SOURCE _CONSOLE
    PRINT t; i
    c = _COPYIMAGE(a, m)
    PRINT "mode arg"; c
    _FREEIMAGE c
    c = _COPYIMAGE(a, 32)
    PRINT "mode 32"; c
    c = _COPYIMAGE(a, 33)
    PRINT "mode 33"; c
    c = _COPYIMAGE(a, 7)
    PRINT "mode 7"; c
    c = _COPYIMAGE(9999)
    PRINT "invalid"; c
    _FREEIMAGE b
    c = _COPYIMAGE(a)
    PRINT "reuse"; c; b
    _FREEIMAGE c: _FREEIMAGE a
NEXT k
PRINT "done"
SYSTEM

handler:
PRINT "error"; ERR
RESUME NEXT
