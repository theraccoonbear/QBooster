' WINDOW and the drawing statements on a 32-bit image: CIRCLE (the radius scales with x, aspect, arcs, STEP), PAINT (colour, border, tile, STEP), DRAW (moves, the cursor it leaves, P), GET and PUT, _PRINTSTRING, POINT(x, y), a window with a viewport
$CONSOLE:ONLY
DIM SHARED errn AS LONG
DIM img AS LONG, k AS LONG
DIM SHARED col(15) AS _UNSIGNED LONG
DIM a(400) AS LONG
FOR k = 1 TO 15: col(k) = _RGB32(0, 0, k * 16): NEXT k
ON ERROR GOTO handler

SUB Show (title AS STRING, img AS LONG)
    DIM c AS LONG, x AS LONG, y AS LONG, s AS STRING, v AS _UNSIGNED LONG, d AS LONG, sr AS LONG
    d = _DEST: sr = _SOURCE
    c = _COPYIMAGE(img)
    _DEST c
    VIEW
    WINDOW
    _SOURCE c
    _DEST _CONSOLE
    PRINT title
    FOR y = 0 TO _HEIGHT(c) - 1
        s = ""
        FOR x = 0 TO _WIDTH(c) - 1
            v = POINT(x, y)
            IF v = &HFF000000~& THEN
                s = s + "."
            ELSEIF (v AND &HFFFFFF00~&) = &HFF000000~& THEN
                s = s + MID$("0123456789ABCDEF", ((v AND 255) \ 16) + 1, 1)
            ELSE
                s = s + "?"
            END IF
        NEXT x
        PRINT s
    NEXT y
    _SOURCE sr
    _DEST d
    _FREEIMAGE c
END SUB

SUB Fresh (img AS LONG)
    DIM d AS LONG
    d = _DEST
    _DEST img
    VIEW
    WINDOW
    LINE (0, 0)-(23, 17), _RGB32(0, 0, 0), BF
    _DEST d
END SUB

SUB Say (s AS STRING)
    DIM d AS LONG
    d = _DEST
    _DEST _CONSOLE
    PRINT s
    _DEST d
END SUB

SUB Cursor (title AS STRING)
    Say title + STR$(POINT(0)) + STR$(POINT(1)) + STR$(POINT(2)) + STR$(POINT(3))
END SUB

img = _NEWIMAGE(24, 18, 32)
_DEST img: _SOURCE img: _DONTBLEND
Fresh img

WINDOW (0, 0)-(10, 10)
CIRCLE (5, 5), 4, col(1)
CIRCLE (5, 5), 2, col(2)
CIRCLE (0, 0), 3, col(3)
Cursor "circle cursor"
CIRCLE STEP(2, 2), 1, col(4)
Cursor "circle step cursor"
Show "circle in a window", img

Fresh img
WINDOW SCREEN (0, 0)-(10, 10)
CIRCLE (5, 5), 4, col(1)
CIRCLE (5, 5), 2, col(2), , , .5
CIRCLE (8, 8), 3, col(3), 0, 3.14159
CIRCLE (3, 3), 3, col(4), -1, -2
Show "circle in a window screen", img

Fresh img
WINDOW (0, 0)-(2, 1)
CIRCLE (1, .5), .4, col(1)
CIRCLE (1, .5), .2, col(2), , , 2
Show "circle with a wide window", img

Fresh img
WINDOW (0, 0)-(100, 100)
LINE (10, 10)-(80, 60), col(1), B
PAINT (30, 30), col(2), col(1)
PAINT STEP(50, 50), col(3), col(1)
PAINT (0, 0), col(4), col(1)
Cursor "paint cursor"
Show "paint in a window", img

Fresh img
WINDOW SCREEN (0, 0)-(100, 100)
LINE (10, 10)-(80, 60), col(1), B
PAINT (30, 30), CHR$(&HAA) + CHR$(&H55) + CHR$(&HAA) + CHR$(&H55), col(1)
Show "paint with a tile in a window screen", img

Fresh img
WINDOW (-10, -10)-(10, 10)
DRAW "BM0,0 C1 R5 D5 L5 U5"
Cursor "draw cursor"
DRAW "BM-5,-5 C2 R3 E2 G2"
Cursor "draw cursor"
DRAW "BM+2,+2 C3 U2"
Cursor "draw relative cursor"
DRAW "C4 R2"
Cursor "draw cursor"
Show "draw in a window", img

Fresh img
WINDOW SCREEN (-10, -10)-(10, 10)
DRAW "BM0,0 C1 R5 D5 L5 U5"
DRAW "BM-5,-5 C2 R3 E2 G2"
Cursor "draw screen cursor"
Show "draw in a window screen", img

Fresh img
WINDOW (0, 0)-(100, 100)
LINE (20, 20)-(50, 50), col(1), B
DRAW "BM30,30 C2 P3,1"
DRAW "BM60,60 C4 R4"
Cursor "draw paint cursor"
Show "draw paint in a window", img

Fresh img
WINDOW (0, 0)-(100, 100)
LINE (20, 20)-(50, 50), col(1), BF
GET (20, 50)-(50, 20), a
Cursor "get cursor"
LINE (0, 0)-(100, 100), col(0), BF
PUT (60, 90), a, PSET
Cursor "put cursor"
PUT (0, 100), a, PSET
Show "get and put in a window", img

Fresh img
WINDOW SCREEN (0, 0)-(100, 100)
LINE (20, 20)-(50, 50), col(2), BF
GET (20, 20)-(50, 50), a
LINE (0, 0)-(100, 100), col(0), BF
PUT (60, 60), a, PSET
Show "get and put in a window screen", img

Fresh img
WINDOW (0, 0)-(100, 100)
_PRINTSTRING (50, 50), "AB"
Cursor "printstring cursor"
Show "printstring in a window", img

Fresh img
WINDOW (0, 0)-(100, 100)
PSET (40, 60), col(1)
Say "point" + STR$(POINT(40, 60) = col(1)) + STR$(POINT(41, 60) = col(1)) + STR$(POINT(40, 61) = col(1)) + STR$(POINT(0, 0)) + STR$(POINT(100, 100)) + STR$(POINT(101, 50)) + STR$(POINT(50, 101))
Say "point rounds" + STR$(POINT(40.4, 60.4) = col(1)) + STR$(POINT(39.6, 59.7) = col(1))

Fresh img
VIEW (6, 4)-(17, 13)
WINDOW (0, 0)-(100, 100)
CIRCLE (50, 50), 40, col(1)
LINE (0, 0)-(100, 100), col(2)
PSET (100, 0), col(3)
Say "point in view and window" + STR$(POINT(50, 50)) + STR$(POINT(100, 0) = col(3)) + STR$(POINT(101, 0))
Cursor "view window cursor"
Show "view and window", img

Fresh img
VIEW SCREEN (6, 4)-(17, 13)
WINDOW SCREEN (0, 0)-(100, 100)
CIRCLE (50, 50), 40, col(1)
LINE (0, 0)-(100, 100), col(2)
PSET (100, 0), col(3)
Show "view screen and window screen", img
SYSTEM

handler:
errn = ERR
RESUME NEXT
