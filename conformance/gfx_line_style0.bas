' LINE with the style argument 0 and the flag omitted (options.bas draws its tick marks as `, , 0`), with B and BF, with an opaque and a translucent colour, and the style -1 and &HFFFF that draw everything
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

Wipe img
LINE (0, 0)-(11, 0), &HFF000001~&, , 0: LINE (0, 2)-(11, 2), &HFF000002~&, , &HFFFF: LINE (0, 4)-(11, 4), &HFF000003~&, , -1
LINE (0, 6)-(11, 9), &HFF000004~&, , 0: LINE (3, 1)-(3, 8), &HFF000005~&, , 0
Show img, "plain lines, style 0, &HFFFF, -1"

Wipe img
LINE (1, 1)-(5, 4), &HFF000011~&, B, 0: LINE (7, 1)-(10, 4), &HFF000012~&, BF, 0: LINE (1, 6)-(5, 8), &HFF000013~&, B, &HFFFF: LINE (7, 6)-(10, 8), &HFF000014~&, BF, &HFFFF
Show img, "B and BF with style 0 and &HFFFF"

Wipe img
LINE (0, 0)-(11, 9), &HFF808080~&, BF
LINE (0, 2)-(11, 2), &H64000000~&, , 0: LINE (0, 5)-(11, 5), &H64000000~&, , &HFFFF
FOR k = 0 TO 3: LINE (1 + k * 3, 1)-(1 + k * 3, 8), &H64000000~&, , 0: NEXT k
_SOURCE img: _DEST _CONSOLE
PRINT "translucent: "; HEX$(POINT(0, 2)); " "; HEX$(POINT(5, 2)); " "; HEX$(POINT(0, 5)); " "; HEX$(POINT(5, 5)); " "; HEX$(POINT(1, 4)); " "; HEX$(POINT(4, 7))
SYSTEM
