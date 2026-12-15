' _PRINTSTRING on 32-bit images: every glyph of the built-in fonts 16, 14 and 8, _PRINTMODE, COLOR with alpha, clipping at negative and partial offsets, fractional positions, the image argument
$CONSOLE:ONLY
DIM img AS LONG, can AS LONG, c AS INTEGER, f AS INTEGER, other AS INTEGER, k AS INTEGER, m AS INTEGER, t AS LONG

SUB Glyphs (img AS LONG, fnt AS INTEGER)
    DIM c AS INTEGER, x AS INTEGER, y AS INTEGER, b AS INTEGER, p AS _UNSIGNED LONG, s AS STRING, odd AS LONG
    odd = 0
    FOR c = 0 TO 255
        _DEST img
        _DONTBLEND
        LINE (0, 0)-(7, 15), &H12345678, BF
        _BLEND
        _PRINTSTRING (0, 0), CHR$(c)
        _SOURCE img
        s = ""
        FOR y = 0 TO 15
            b = 0
            FOR x = 0 TO 7
                p = POINT(x, y)
                IF p = &HFFFFFFFF~& THEN
                    b = b + 2 ^ (7 - x)
                ELSEIF y >= fnt AND p <> &H12345678 THEN
                    odd = odd + 1
                ELSEIF y < fnt AND p <> &HFF000000~& THEN
                    odd = odd + 1
                END IF
            NEXT x
            IF y < fnt THEN s = s + RIGHT$("0" + HEX$(b), 2)
        NEXT y
        _DEST _CONSOLE
        PRINT c; s
    NEXT c
    PRINT "pixels neither glyph, background nor untouched:"; odd
END SUB

SUB Show (img AS LONG, title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING, p AS _UNSIGNED LONG
    _SOURCE img
    _DEST _CONSOLE
    PRINT title
    FOR y = 0 TO _HEIGHT(img) - 1
        s = ""
        FOR x = 0 TO _WIDTH(img) - 1
            p = POINT(x, y)
            IF p = &HFF336699~& THEN
                s = s + "."
            ELSEIF p = &HFFFFFF00~& THEN
                s = s + "F"
            ELSEIF p = &HFF0000FF~& THEN
                s = s + "B"
            ELSE
                s = s + "?"
            END IF
        NEXT x
        PRINT s
    NEXT y
END SUB

SUB Canvas (img AS LONG)
    _DEST img
    LINE (0, 0)-(_WIDTH(img) - 1, _HEIGHT(img) - 1), &HFF336699, BF
END SUB

img = _NEWIMAGE(8, 16, 32)
_DEST img: t = _FONT: _DEST _CONSOLE
PRINT "font 16 (default for a 32-bit _NEWIMAGE, font"; t; ")"
Glyphs img, 16
_FONT 14, img
PRINT "font 14"
Glyphs img, 14
_FONT 8, img
_DEST img: t = _FONT: _DEST _CONSOLE
PRINT "font 8"; t
Glyphs img, 8

can = _NEWIMAGE(24, 18, 32)
FOR m = 1 TO 3
    Canvas can
    COLOR &HFFFFFF00~&, &HFF0000FF~&
    IF m = 1 THEN _PRINTMODE _KEEPBACKGROUND
    IF m = 2 THEN _PRINTMODE _ONLYBACKGROUND
    IF m = 3 THEN _PRINTMODE _FILLBACKGROUND
    _PRINTSTRING (1, 1), "Ab#"
    IF m = 1 THEN Show can, "_KEEPBACKGROUND"
    IF m = 2 THEN Show can, "_ONLYBACKGROUND"
    IF m = 3 THEN Show can, "_FILLBACKGROUND"
NEXT m

Canvas can
COLOR &HFFFFFF00~&, &HFF0000FF~&
_PRINTSTRING (-3, -5), "XY"
_PRINTSTRING (19, 9), "Z"
_PRINTSTRING (9, 30), "Q"
_PRINTSTRING (-20, 0), "W"
_PRINTSTRING (5, 5), ""
Show can, "negative and partial offsets"

Canvas can
_PRINTSTRING (2.7, 1.2), "%"
_PRINTSTRING (12.5, -0.9), "%"
Show can, "fractional positions"
Canvas can
_PRINTSTRING (-0.5, 2.9), "/"
_PRINTSTRING (14.9, -1.5), "/"
Show can, "fractional negative positions"

Canvas can
_FONT 8
_PRINTSTRING (0, 0), "hi"
_FONT 16
_PRINTSTRING (16, 1), "j"
Show can, "_FONT 8 then 16 on the destination"

PRINT "alpha colours"
FOR k = 0 TO 3
    Canvas can
    IF k = 0 THEN COLOR &H80FF0000~&, &H40000000
    IF k = 1 THEN COLOR &H7F00FF00, &HC0FFFFFF~&
    IF k = 2 THEN COLOR &HFFFF0000~&, 0
    IF k = 3 THEN COLOR &H01FFFFFF, &HFE000000~&
    _PRINTSTRING (0, 0), CHR$(219) + " "
    _SOURCE can: _DEST _CONSOLE
    PRINT HEX$(POINT(1, 1)); " "; HEX$(POINT(12, 1)); " "; HEX$(POINT(1, 15)); " "; HEX$(POINT(20, 3))
NEXT k
_DEST can: _DONTBLEND
COLOR &H80FF0000~&, &H40000000
_PRINTSTRING (0, 0), CHR$(219) + " "
_SOURCE can: _DEST _CONSOLE
PRINT "dontblend "; HEX$(POINT(1, 1)); " "; HEX$(POINT(12, 1)); " "; HEX$(POINT(20, 3))

PRINT "image argument"
_DEST can: _BLEND: COLOR &HFFFFFF00~&, &HFF0000FF~&
Canvas can
_DEST img
_PRINTSTRING (4, 2), "k", can
t = _DEST
_DEST _CONSOLE
PRINT t; img
_PRINTSTRING (14, 2), "k", can
PRINT _DEST
Show can, "printed through the image argument, with that image's colours"
SYSTEM
