' _PUTIMAGE on 32-bit images: every coordinate form, stretching, mirroring and flipping, clipping on both images, blending with _BLEND/_DONTBLEND on source and destination
$CONSOLE:ONLY
DIM src AS LONG, dst AS LONG, big AS LONG, x AS INTEGER, y AS INTEGER, k AS INTEGER

SUB Show (img AS LONG, title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING, c AS _UNSIGNED LONG
    _SOURCE img
    _DEST _CONSOLE
    PRINT title
    FOR y = 0 TO _HEIGHT(img) - 1
        s = ""
        FOR x = 0 TO _WIDTH(img) - 1
            c = POINT(x, y)
            IF c = 0 THEN s = s + " .." ELSE s = s + " " + RIGHT$("0" + HEX$(c AND &HFF~&), 2)
        NEXT x
        PRINT s
    NEXT y
END SUB

SUB Wipe (img AS LONG)
    _DEST img
    _DONTBLEND
    LINE (0, 0)-(_WIDTH(img) - 1, _HEIGHT(img) - 1), 0, BF
    _BLEND
END SUB

src = _NEWIMAGE(4, 3, 32)
_DEST src
FOR y = 0 TO 2: FOR x = 0 TO 3: PSET (x, y), _RGB32(0, 0, 16 * (y + 1) + x + 1): NEXT x: NEXT y
dst = _NEWIMAGE(12, 10, 32)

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
big = _NEWIMAGE(4, 3, 32)
Wipe big
_PUTIMAGE , src, big
Show big, ",src,dst: same size"

PRINT "blending: alpha 0 1 127 128 200 255 over FF102030, 80FFFFFF, 00000000, 01ABCDEF"
_FREEIMAGE src: _FREEIMAGE big
src = _NEWIMAGE(6, 1, 32)
_DEST src: _DONTBLEND
PSET (0, 0), &H00C86407: PSET (1, 0), &H01C86407: PSET (2, 0), &H7FC86407: PSET (3, 0), &H80C86407: PSET (4, 0), &HC8C86407~&: PSET (5, 0), &HFFC86407~&
_BLEND
big = _NEWIMAGE(6, 4, 32)
FOR k = 0 TO 3
    _DEST big: _DONTBLEND
    LINE (0, 0)-(5, 0), &HFF102030~&: LINE (0, 1)-(5, 1), &H80FFFFFF~&: LINE (0, 2)-(5, 2), 0: LINE (0, 3)-(5, 3), &H01ABCDEF
    _BLEND
    IF k = 1 THEN _DONTBLEND src
    IF k = 2 THEN _BLEND src: _DONTBLEND big
    IF k = 3 THEN _DONTBLEND src: _DONTBLEND big
    FOR y = 0 TO 3: _PUTIMAGE (0, y), src, big: NEXT y
    _SOURCE big: _DEST _CONSOLE
    IF k = 0 THEN PRINT "both blend" ELSE IF k = 1 THEN PRINT "source dontblend" ELSE IF k = 2 THEN PRINT "destination dontblend" ELSE PRINT "neither"
    FOR y = 0 TO 3
        FOR x = 0 TO 5: PRINT HEX$(POINT(x, y)); " ";: NEXT x
        PRINT
    NEXT y
NEXT k
_BLEND src: _BLEND big
_DEST big: _DONTBLEND
LINE (0, 0)-(5, 3), &HFF102030~&, BF
_BLEND
_PUTIMAGE (0, 0)-(5, 1), src, big: _PUTIMAGE (5, 2)-(0, 3), src, big: _PUTIMAGE (0, 3), src, big, (5, 0)-(0, 0)
_SOURCE big: _DEST _CONSOLE
PRINT "stretched, mirrored"
FOR y = 0 TO 3
    FOR x = 0 TO 5: PRINT HEX$(POINT(x, y)); " ";: NEXT x
    PRINT
NEXT y
SYSTEM
