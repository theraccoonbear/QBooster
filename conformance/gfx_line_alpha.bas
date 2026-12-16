' LINE with a translucent colour and no style argument on 32-bit images (SSS's scanlines, chevrons, sparks and fades): plain lines of every slope, crossing lines, a zero-length line, B and BF of zero height and width, clipping, _RGBA colours, _DONTBLEND
$CONSOLE:ONLY
DIM img AS LONG
img = _NEWIMAGE(12, 10, 32)

SUB Show (img AS LONG, title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING, c AS _UNSIGNED LONG
    _SOURCE img
    _DEST _CONSOLE
    PRINT title
    FOR y = 0 TO _HEIGHT(img) - 1
        s = ""
        FOR x = 0 TO _WIDTH(img) - 1
            c = POINT(x, y)
            IF c = &HFF808080~& THEN s = s + " ." ELSE s = s + " " + HEX$(c)
        NEXT x
        PRINT s
    NEXT y
END SUB

SUB Ground (img AS LONG)
    _DEST img
    _DONTBLEND
    LINE (0, 0)-(_WIDTH(img) - 1, _HEIGHT(img) - 1), &HFF808080~&, BF
    _BLEND
END SUB

Ground img
LINE (0, 0)-(11, 0), &H80FF0000~&: LINE (11, 9)-(0, 9), &H7F00FF00~&: LINE (0, 1)-(0, 8), &H400000FF~&: LINE (11, 8)-(11, 1), &HC0FFFFFF~&
LINE (1, 2)-(10, 2), &H1C000012~&
Show img, "horizontal and vertical"

Ground img
LINE (1, 1)-(10, 8), &H80FF0000~&: LINE (10, 1)-(1, 8), &H80FF0000~&
Show img, "diagonals crossing"

Ground img
LINE (0, 0)-(11, 3), &H64FFFF00~&: LINE (2, 9)-(4, 0), &H64FFFF00~&: LINE (11, 5)-(5, 9), &H3200FFFF~&
Show img, "shallow and steep"

Ground img
LINE (0, 4)-(11, 4), &H80FF0000~&: LINE (5, 0)-(5, 9), &H80FF0000~&
LINE (3, 7)-(3, 7), &H80FFFFFF~&: LINE (8, 7)-(8, 7), &H01000000
Show img, "crossing at a point, zero length"

Ground img
LINE (1, 1)-(10, 1), &H80FF0000~&, BF: LINE (1, 3)-(1, 8), &H80FF0000~&, BF: LINE (3, 3)-(3, 3), &H80FF0000~&, BF
LINE (5, 3)-(10, 3), &H80FF0000~&, B: LINE (5, 5)-(5, 8), &H80FF0000~&, B: LINE (7, 5)-(7, 5), &H80FF0000~&, B
LINE (9, 6)-(10, 7), &H80FF0000~&, B
Show img, "B and BF of zero height and width"

Ground img
LINE (-5, -3)-(15, 12), &H80FF0000~&: LINE (-4, 9)-(20, 1), &H8000FF00~&: LINE (8, 40)-(8, -40), &H800000FF~&
Show img, "clipped"

Ground img
_DEST img
LINE (0, 1)-(11, 1), _RGBA(0, 0, 18, 28): LINE (0, 3)-(11, 6), _RGBA(255, 50, 40, 70): LINE (2, 8)-(2, 8), _RGBA(255, 255, 0, 200)
LINE (6, 8)-(11, 8), _RGBA(0, 0, 8, 175), BF
Show img, "_RGBA colours"

Ground img
_DEST img: _DONTBLEND
LINE (0, 2)-(11, 2), &H80FF0000~&: LINE (1, 1)-(10, 8), &H40112233: LINE (4, 6)-(4, 6), &H00FFFFFF
_BLEND
Show img, "dontblend"

SYSTEM
