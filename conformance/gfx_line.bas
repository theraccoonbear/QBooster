' LINE on 32-bit images: plain lines of every slope and direction, B and BF (reversed corners, alpha 127/128/other, double-blended B corners), clipping at every edge, style, default colour, rounding
$CONSOLE:ONLY
DIM img AS LONG, k AS INTEGER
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
            IF c = 0 THEN s = s + " ." ELSE s = s + " " + HEX$(c AND &HFF~&)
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

Wipe img
LINE (0, 0)-(11, 0), &HFF000001~&: LINE (11, 9)-(0, 9), &HFF000002~&: LINE (0, 1)-(0, 8), &HFF000003~&: LINE (11, 8)-(11, 1), &HFF000004~&
LINE (1, 1)-(10, 8), &HFF000005~&: LINE (10, 1)-(1, 8), &HFF000006~&
Show img, "axes and diagonals"

Wipe img
LINE (0, 0)-(11, 3), &HFF000011~&: LINE (11, 5)-(0, 9), &HFF000012~&: LINE (2, 0)-(4, 9), &HFF000013~&: LINE (9, 9)-(6, 0), &HFF000014~&: LINE (5, 5)-(5, 5), &HFF000015~&
Show img, "shallow and steep, both directions, single point"

Wipe img
LINE (-5, -3)-(15, 12), &HFF000021~&: LINE (-4, 9)-(20, 1), &HFF000022~&: LINE (3, -20)-(6, 30), &HFF000023~&: LINE (14, 2)-(-9, 7), &HFF000024~&
LINE (30, 4)-(-30, 4), &HFF000025~&: LINE (8, 40)-(8, -40), &HFF000026~&: LINE (-5, -5)-(-1, 20), &HFF000027~&: LINE (13, 0)-(20, 9), &HFF000028~&
Show img, "clipped lines"

Wipe img
LINE (-3, 2)-(5, -6), &HFF000031~&: LINE (5, 12)-(15, 4), &HFF000032~&: LINE (-2, 12)-(3, 7), &HFF000033~&: LINE (2, 4)-(-6, 5), &HFF000034~&
LINE (9, 2)-(17, 5), &HFF000035~&: LINE (6, 6)-(10, 13), &HFF000036~&: LINE (4, -1)-(7, 3), &HFF000037~&
Show img, "clipped at one end"

Wipe img
LINE (1, 1)-(4, 3), &HFF000041~&, B: LINE (10, 8)-(6, 5), &HFF000042~&, BF: LINE (-3, 6)-(2, 20), &HFF000043~&, BF: LINE (9, -4)-(30, 2), &HFF000044~&, B
LINE (40, 40)-(50, 50), &HFF000045~&, BF: LINE (5, 0)-(5, 0), &HFF000046~&, BF: LINE (7, 1)-(7, 3), &HFF000047~&, B
Show img, "B and BF, reversed corners, clipped, offscreen"

Wipe img
LINE (0, 0)-(11, 9), &HFF808080~&, BF
LINE (1, 1)-(4, 4), &H80FF0000~&, B: LINE (6, 1)-(10, 4), &H7F00FF00~&, B: LINE (1, 6)-(4, 8), &H400000FF~&, B: LINE (6, 6)-(10, 8), &HC0FFFFFF~&, BF
LINE (2, 2)-(3, 3), &H80FFFFFF~&, BF: LINE (7, 2)-(9, 3), &H7F000000~&, BF: LINE (8, 7)-(9, 7), 0, BF
_SOURCE img: _DEST _CONSOLE
FOR k = 0 TO 9: PRINT HEX$(POINT(k, k MOD 10)); " "; HEX$(POINT(k + 1, 1)); " "; HEX$(POINT(k, 7)); " "; HEX$(POINT(11 - k, 3)): NEXT k
PRINT HEX$(POINT(1, 1)); " "; HEX$(POINT(4, 4)); " "; HEX$(POINT(6, 1)); " "; HEX$(POINT(1, 6)); " "; HEX$(POINT(2, 7))

Wipe img
_DEST img: _DONTBLEND
LINE (0, 0)-(11, 9), &H40FF00FF~&, BF: LINE (2, 2)-(8, 6), &H80123456~&, B
_SOURCE img: _DEST _CONSOLE
PRINT "dontblend"; HEX$(POINT(0, 0)); " "; HEX$(POINT(2, 2)); " "; HEX$(POINT(5, 4))

Wipe img
_DEST img
LINE (0, 0)-(11, 0), &HFF000051~&, , &HF0F0: LINE (0, 2)-(11, 2), &HFF000052~&, , &HAAAA: LINE (0, 3)-(9, 9), &HFF000053~&, , &H8001
LINE (-5, 5)-(11, 5), &HFF000054~&, , &HF000: LINE (1, 6)-(10, 8), &HFF000055~&, B, &HCCCC
Show img, "styles"

Wipe img
_DEST img
COLOR &HFF000061~&
LINE (0, 0)-(3, 0): LINE (0, 2)-(3, 3), , B: LINE (5, 2)-(6, 3), , BF
LINE (1.5, 5)-(4.5, 5), &HFF000062~&: LINE (0.5, 6.5)-(2.5, 8.5), &HFF000063~&, BF: LINE (6.4, 5.6)-(9.6, 8.4), &HFF000064~&, B
LINE -(11, 9), &HFF000065~&: LINE STEP(-1, -1)-STEP(-2, 0), &HFF000066~&
Show img, "default colour, rounding, LINE -(x,y) and STEP"
SYSTEM
