' PRESET: the background colour without a colour argument, the colour given, STEP, the graphics cursor and the colour PAINT and DRAW then use, on 32-bit and palette images and SCREEN modes, with VIEW and WINDOW, on a text destination
$CONSOLE:ONLY
DIM SHARED errn AS LONG
DIM img AS LONG, pal AS LONG, k AS LONG, x AS LONG, y AS LONG, m AS LONG
DIM SHARED col(15) AS _UNSIGNED LONG
FOR k = 1 TO 15: col(k) = _RGB32(0, 0, k * 16): NEXT k
ON ERROR GOTO handler

SUB Say (s AS STRING)
    DIM d AS LONG
    d = _DEST
    _DEST _CONSOLE
    PRINT s
    _DEST d
END SUB

SUB Rows (title AS STRING, im AS LONG, w AS LONG, h AS LONG)
    DIM x AS LONG, y AS LONG, s AS STRING, d AS LONG, sr AS LONG, v AS _UNSIGNED LONG
    d = _DEST: sr = _SOURCE
    _SOURCE im
    _DEST _CONSOLE
    PRINT title
    FOR y = 0 TO h - 1
        s = ""
        FOR x = 0 TO w - 1
            v = POINT(x, y)
            IF _PIXELSIZE(im) = 4 THEN
                IF v = &HFF000000~& THEN
                    s = s + "."
                ELSEIF (v AND &HFFFFFF00~&) = &HFF000000~& THEN
                    s = s + MID$("0123456789ABCDEF", ((v AND 255) \ 16) + 1, 1)
                ELSE
                    s = s + "?"
                END IF
            ELSE
                IF v = 0 THEN s = s + "." ELSE s = s + MID$("0123456789ABCDEF", (v AND 15) + 1, 1)
            END IF
        NEXT x
        PRINT s
    NEXT y
    _SOURCE sr
    _DEST d
END SUB

img = _NEWIMAGE(12, 6, 32)
_DEST img: _SOURCE img: _DONTBLEND
LINE (0, 0)-(11, 5), col(7), BF
PRESET (1, 1)
PRESET (3, 1), col(2)
PRESET STEP(2, 0)
PRESET STEP(2, 0), col(3)
PRESET STEP(-1, 2), col(4)
Say "cursor" + STR$(POINT(0)) + STR$(POINT(1))
Rows "default background", img, 12, 6

COLOR col(1), col(5)
LINE (0, 0)-(11, 5), col(7), BF
PRESET (1, 1)
PSET (3, 1)
PRESET (5, 1), col(2)
PRESET STEP(2, 0)
PSET STEP(2, 0)
Rows "background and foreground set", img, 12, 6

COLOR , col(6)
PRESET (1, 4)
Say "draw color after preset" + STR$(POINT(0)) + STR$(POINT(1))
Rows "background changed", img, 12, 6

LINE (0, 0)-(11, 5), col(7), BF
PRESET (-1, 0)
PRESET (12, 0)
PRESET (0, 6)
PRESET (11.5, 5.5), col(1)
PRESET (.4, .4)
Rows "off the image and rounding", img, 12, 6

LINE (0, 0)-(11, 5), col(7), BF
COLOR col(1), col(4)
PRESET (2, 2)
LINE (0, 0)-(11, 5), , BF
Say "preset colour for paint"
PAINT (6, 3)
Rows "line after preset", img, 12, 6

LINE (0, 0)-(11, 5), col(7), BF
VIEW (3, 2)-(8, 4)
PRESET (0, 0)
PRESET (5, 2)
PRESET (6, 2)
PRESET (1, 1), col(1)
Rows "view", img, 12, 6
VIEW

LINE (0, 0)-(11, 5), col(7), BF
WINDOW (0, 0)-(1, 1)
PRESET (0, 0)
PRESET (1, 1)
PRESET (.5, .5), col(2)
PRESET STEP(.25, .25), col(3)
Rows "window", img, 12, 6
WINDOW

pal = _NEWIMAGE(12, 6, 256)
_DEST pal: _SOURCE pal
LINE (0, 0)-(11, 5), 7, BF
PRESET (1, 1)
COLOR 15, 9
PRESET (3, 1)
PRESET (5, 1), 2
PRESET STEP(2, 0), 300
PRESET STEP(2, 0), 258
PRESET STEP(0, 2), -1
Rows "256 colour image", pal, 12, 6

FOR m = 0 TO 8
    SELECT CASE m
    CASE 0: SCREEN 13
    CASE 1: SCREEN 12
    CASE 2: SCREEN 9
    CASE 3: SCREEN 7
    CASE 4: SCREEN 1
    CASE 5: SCREEN 2
    CASE 6: SCREEN 8
    CASE 7: SCREEN 10
    CASE 8: SCREEN 11
    END SELECT
    COLOR 1, 2
    PSET (4, 4), 1
    PRESET (4, 4)
    PRESET (6, 4), 3
    PRESET STEP(1, 0)
    PRESET STEP(1, 0), 1
    Say "screen" + STR$(m) + STR$(POINT(4, 4)) + STR$(POINT(6, 4)) + STR$(POINT(7, 4)) + STR$(POINT(8, 4))
NEXT m
SCREEN 7
COLOR 5, 6
CLS
PRESET (10, 10)
PRESET (11, 10), 4
Say "screen 7" + STR$(POINT(10, 10)) + STR$(POINT(11, 10))
SCREEN 7, , 1, 0
COLOR 5, 9
PRESET (20, 20)
Say "page 1" + STR$(POINT(20, 20))
SCREEN 7, , 0, 0
Say "page 0" + STR$(POINT(20, 20))

SCREEN 0
errn = 0
PRESET (1, 1)
Say "text screen error" + STR$(errn)
_DEST _CONSOLE
errn = 0
PRESET (1, 1), 4
Say "console error" + STR$(errn)
pal = _NEWIMAGE(20, 10, 0)
_DEST pal
errn = 0
PRESET (1, 1)
Say "text image error" + STR$(errn)
SYSTEM

handler:
errn = ERR
RESUME NEXT
