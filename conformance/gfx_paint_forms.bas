' PAINT argument forms: every combination of paint, border and background given or left empty, trailing empty slots, a background with a colour (error 5), an empty tile pattern (error 5), a text destination (error 5 for a colour, nothing for a tile), the graphics cursor after an error
$CONSOLE:ONLY
DIM SHARED img AS LONG
DIM t AS STRING, b AS STRING
img = _NEWIMAGE(24, 16, 32)

ON ERROR GOTO handler

t = CHR$(&HF0) + CHR$(&H0F) + CHR$(&H33) + CHR$(&HCC)
b = "background"

Form 0
PAINT (5, 5)
Form 1
PAINT (5, 5),
Form 2
PAINT (5, 5), ,
Form 3
PAINT (5, 5), &HFFFF0000~&
Form 4
PAINT (5, 5), , &HFF00FF00~&
Form 5
PAINT (5, 5), &HFFFF0000~&, &HFF00FF00~&
Form 6
PAINT (5, 5), &HFFFF0000~&,
Form 7
PAINT (5, 5), , , b
Form 8
PAINT (5, 5), &HFFFF0000~&, , b
Form 9
PAINT (5, 5), , &HFF00FF00~&, ""
Form 10
PAINT (5, 5), &HFFFF0000~&, &HFF00FF00~&, b
Form 11
PAINT (5, 5), t
Form 12
PAINT (5, 5), t,
Form 13
PAINT (5, 5), t, 0
Form 14
PAINT (5, 5), t, , b
Form 15
PAINT (5, 5), t, 255, b
Form 16
PAINT (5, 5), ""
Form 17
PAINT (5, 5), "", 0
Form 18
PAINT STEP(-2, -2), t, , ""
Form 19
PAINT STEP(1, 1), &HFFFF0000~&, &HFF00FF00~&, b
Form 20
PAINT (5, 5), t + "x", 1, LEFT$(b, 3)
Form -1

_DEST _CONSOLE
PRINT "text destination"
PAINT (1, 1), &HFFFF0000~&
PAINT STEP(1, 1)
PAINT (1, 1), t
PAINT (1, 1), t, 7, b
PAINT (1, 1), ""
PRINT "done"
SYSTEM

handler:
_DEST _CONSOLE
PRINT "error"; ERR
RESUME NEXT

SUB Form (n AS INTEGER)
    STATIC last AS INTEGER, started AS INTEGER
    IF started THEN
        _DEST img
        PSET STEP(0, 0), &HFFFFFFFF~&
        _DEST _CONSOLE
        PRINT last; Sum$
    END IF
    started = -1
    last = n
    _DEST img
    _DONTBLEND
    LINE (0, 0)-(23, 15), &HFF000000~&, BF
    _BLEND
    COLOR &HFF336699~&
    LINE (2, 2)-(20, 12), &HFF00FF00~&, B
    LINE (10, 2)-(10, 12), &HFF336699~&
    PSET (3, 4), &HFF000000~&
END SUB

FUNCTION Sum$
    DIM x AS INTEGER, y AS INTEGER, h AS LONG, c AS _UNSIGNED LONG
    _SOURCE img
    FOR y = 0 TO _HEIGHT(img) - 1
        FOR x = 0 TO _WIDTH(img) - 1
            c = POINT(x, y)
            h = (h * 33 + x * 64 + y + _BLUE32(c) * 7 + _GREEN32(c) * 3 + _RED32(c) + _ALPHA32(c) * 5) MOD 1000003
        NEXT x
    NEXT y
    Sum$ = STR$(h)
END FUNCTION
