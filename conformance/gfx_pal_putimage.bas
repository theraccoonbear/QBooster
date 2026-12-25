' _PUTIMAGE with palette images: palette to 32-bit (through the source palette, the palette's own alpha kept, no blending), palette to palette (index copy), every coordinate form with stretching, mirroring and clipping, the source's clear colour is not set so every index is drawn, 32-bit to palette is error 5
$CONSOLE:ONLY
DIM SHARED src AS LONG, dst AS LONG, f AS LONG, k AS INTEGER, x AS INTEGER, y AS INTEGER, m AS LONG

SUB Show (img AS LONG, title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING, c AS _UNSIGNED LONG
    _SOURCE img
    PRINT title
    FOR y = 0 TO _HEIGHT(img) - 1
        s = ""
        FOR x = 0 TO _WIDTH(img) - 1
            c = POINT(x, y)
            IF c = 0 THEN s = s + " ..." ELSE s = s + " " + RIGHT$("00" + HEX$(c), 3)
        NEXT x
        PRINT s
    NEXT y
    _SOURCE _CONSOLE
END SUB

SUB Wipe (img AS LONG)
    DIM d AS LONG
    d = _DEST
    _DEST img
    IF _WIDTH(img) > 0 THEN LINE (0, 0)-(_WIDTH(img) - 1, _HEIGHT(img) - 1), 0, BF
    _DEST d
END SUB

SUB Forms
    Wipe dst
    _PUTIMAGE (0, 0), src, dst: _PUTIMAGE (5, 1), src, dst: _PUTIMAGE (-2, 7), src, dst: _PUTIMAGE (10, -1), src, dst: _PUTIMAGE (9.5, 8.5), src, dst
    _PUTIMAGE (-4, 0), src, dst: _PUTIMAGE (12, 0), src, dst
    Show dst, "(x,y),src,dst"
    Wipe dst
    _PUTIMAGE (0, 0)-(7, 5), src, dst: _PUTIMAGE (11, 0)-(8, 2), src, dst: _PUTIMAGE (8, 9)-(11, 7), src, dst: _PUTIMAGE (2, 9)-(0, 6), src, dst
    Show dst, "(x1,y1)-(x2,y2),src,dst: stretch, mirror, flip, both"
    Wipe dst
    _PUTIMAGE (-3, -2)-(6, 4), src, dst: _PUTIMAGE (8, 5)-(14, 13), src, dst: _PUTIMAGE (6, 9)-(2, 5), src, dst
    Show dst, "stretched and clipped"
    Wipe dst
    _PUTIMAGE (0, 0)-(1, 1), src, dst: _PUTIMAGE (3, 0)-(5, 0), src, dst: _PUTIMAGE (7, 0)-(7, 0), src, dst: _PUTIMAGE (9, 0)-(10, 5), src, dst: _PUTIMAGE (0, 3)-(6, 4), src, dst
    _PUTIMAGE (0, 6)-(2.6, 8.4), src, dst
    Show dst, "shrinking"
    Wipe dst
    _PUTIMAGE (0, 0), src, dst, (1, 1)-(2, 2): _PUTIMAGE (4, 0), src, dst, (3, 0)-(0, 1): _PUTIMAGE (9, 0), src, dst, (0, 2)-(2, 0)
    _PUTIMAGE (0, 4), src, dst, (-1, -1)-(2, 1): _PUTIMAGE (5, 4), src, dst, (2, 1)-(6, 5): _PUTIMAGE (-1, 8), src, dst, (0, 0)-(3, 1)
    _PUTIMAGE (10, 7), src, dst, (0, 0)-(3, 2)
    Show dst, "(x,y),src,dst,(sx1,sy1)-(sx2,sy2)"
    Wipe dst
    _PUTIMAGE (0, 0)-(3, 2), src, dst, (0, 0)-(3, 2): _PUTIMAGE (5, 0)-(6, 1), src, dst, (2, 2)-(3, 1): _PUTIMAGE (8, 0)-(11, 5), src, dst, (1, 0)-(2, 2)
    _PUTIMAGE (0, 4)-(5, 8), src, dst, (3, 2)-(0, 0): _PUTIMAGE (11, 9)-(7, 7), src, dst, (0, 0)-(1, 1)
    Show dst, "(x1,y1)-(x2,y2),src,dst,(sx1,sy1)-(sx2,sy2)"
    Wipe dst
    _PUTIMAGE (0, 0)-(2, 1), src, dst, (1, 1): _PUTIMAGE (6, 3)-(4, 0), src, dst, (0, 0): _PUTIMAGE (8, 0)-(11, 2), src, dst, (2, 1)
    Show dst, "(x1,y1)-(x2,y2),src,dst,(sx1,sy1)"
    Wipe dst
    _PUTIMAGE , src, dst, (1, 0)-(2, 1)
    Show dst, ",src,dst,(sx1,sy1)-(sx2,sy2)"
    Wipe dst
    _PUTIMAGE , src, dst
    Show dst, ",src,dst: whole onto whole"
    Wipe dst
    _DEST dst: _SOURCE src
    _PUTIMAGE (1, 1)
    _PUTIMAGE (6, 6)-(9, 8)
    _DEST _CONSOLE: _SOURCE _CONSOLE
    Show dst, "defaults: _SOURCE and _DEST"
END SUB

ON ERROR GOTO handler

src = _NEWIMAGE(4, 3, 256)
_DEST src
FOR y = 0 TO 2: FOR x = 0 TO 3: PSET (x, y), 16 * (y + 1) + x + 1: NEXT x: NEXT y
_DEST _CONSOLE
_PALETTECOLOR 17, &H80102030~&, src
_PALETTECOLOR 18, &H00405060~&, src

PRINT "256 onto 32"
dst = _NEWIMAGE(12, 10, 32)
Forms
PRINT "256 onto 256"
_FREEIMAGE dst
dst = _NEWIMAGE(12, 10, 256)
Forms
PRINT "256 onto 13"
_FREEIMAGE dst
dst = _NEWIMAGE(12, 10, 13)
Forms
_FREEIMAGE src
src = _NEWIMAGE(4, 3, 13)
_DEST src
FOR y = 0 TO 2: FOR x = 0 TO 3: PSET (x, y), 16 * (y + 1) + x + 1: NEXT x: NEXT y
_DEST _CONSOLE
PRINT "13 onto 13"
Forms
PRINT "13 onto 32"
_FREEIMAGE dst
dst = _NEWIMAGE(12, 10, 32)
Forms

PRINT "palette alpha"
_FREEIMAGE src
src = _NEWIMAGE(6, 1, 256)
_DEST src
FOR x = 0 TO 5: PSET (x, 0), x: NEXT x
_DEST _CONSOLE
_PALETTECOLOR 0, &H00C86407~&, src
_PALETTECOLOR 1, &H01C86407~&, src
_PALETTECOLOR 2, &H7FC86407~&, src
_PALETTECOLOR 3, &H80C86407~&, src
_PALETTECOLOR 4, &HC8C86407~&, src
_PALETTECOLOR 5, &HFFC86407~&, src
f = _NEWIMAGE(6, 4, 32)
FOR k = 0 TO 3
    _DEST f: _DONTBLEND
    LINE (0, 0)-(5, 0), &HFF102030~&: LINE (0, 1)-(5, 1), &H80FFFFFF~&: LINE (0, 2)-(5, 2), 0: LINE (0, 3)-(5, 3), &H01ABCDEF
    _BLEND
    IF k = 2 THEN _DONTBLEND f
    FOR y = 0 TO 3: _PUTIMAGE (0, y), src, f: NEXT y
    _SOURCE f: _DEST _CONSOLE
    PRINT "destination"; k
    FOR y = 0 TO 3
        FOR x = 0 TO 5: PRINT HEX$(POINT(x, y)); " ";: NEXT x
        PRINT
    NEXT y
NEXT k
PRINT "after PALETTE (no alpha in the entry)"
_DEST src
PALETTE 1, &H3F
_DEST f: _BLEND
LINE (0, 0)-(5, 3), &HFF102030~&, BF
_DEST _CONSOLE
_PUTIMAGE (0, 0), src, f
_SOURCE f
FOR x = 0 TO 5: PRINT HEX$(POINT(x, 0)); " ";: NEXT x
PRINT

PRINT "32 onto palette"
dst = _NEWIMAGE(6, 4, 256)
_PUTIMAGE (0, 0), f, dst
_PUTIMAGE , f, dst
_PUTIMAGE (1, 1)-(3, 3), f, dst
PRINT "invalid handles and a text page as destination"
_PUTIMAGE (0, 0), -9999, dst
_PUTIMAGE (0, 0), src, -9999
_PUTIMAGE (0, 0), src, 9999
PRINT "done"
SYSTEM

handler:
PRINT "error"; ERR
RESUME NEXT
