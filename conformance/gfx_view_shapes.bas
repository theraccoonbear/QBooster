' VIEW and the drawing statements on a 32-bit image: CIRCLE (arcs, aspect, radius lines, STEP, centre outside), PAINT (colour, border, tile, STEP, a start outside), DRAW (relative and absolute moves, the position after it, P), GET and PUT (offset, _CLIP, verbs), _PRINTSTRING (clipped but not moved)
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

img = _NEWIMAGE(24, 18, 32)
_DEST img: _SOURCE img: _DONTBLEND
Fresh img

VIEW (6, 4)-(17, 13)
CIRCLE (6, 5), 4, col(1)
CIRCLE (0, 0), 3, col(2)
CIRCLE (-4, 2), 6, col(3)
CIRCLE (30, 30), 5, col(4)
Say "circle cursor" + STR$(POINT(0)) + STR$(POINT(1))
CIRCLE STEP(2, 1), 2, col(5)
Say "circle cursor" + STR$(POINT(0)) + STR$(POINT(1))
Show "circle in a view", img

Fresh img
VIEW SCREEN (6, 4)-(17, 13)
CIRCLE (10, 8), 5, col(1)
CIRCLE (6, 4), 3, col(2)
CIRCLE (0, 0), 3, col(3)
Show "circle in a view screen", img

Fresh img
VIEW (6, 4)-(17, 13)
CIRCLE (5, 5), 4, col(1), 0, 3.14159
CIRCLE (5, 5), 3, col(2), -0.5, -2.5
CIRCLE (5, 5), 4, col(3), , , .5
CIRCLE (5, 5), 2, col(4), 3.14159, 0
CIRCLE (1, 1), 6, col(5), , , 2
Show "arcs and aspect in a view", img

Fresh img
VIEW (4, 3)-(19, 14)
LINE (2, 2)-(11, 8), col(1), B
LINE (4, 4)-(7, 6), col(1), B
PAINT (3, 3), col(2), col(1)
PAINT (5, 5), col(3), col(1)
PAINT (-1, 3), col(4), col(1)
PAINT (30, 3), col(5), col(1)
Show "paint colour and border", img

Fresh img
VIEW (4, 3)-(11, 8)
PAINT (1, 1), col(6)
Show "paint stops at the view", img

Fresh img
LINE (0, 0)-(23, 17), col(7), B
LINE (10, 0)-(10, 17), col(7)
VIEW SCREEN (4, 3)-(19, 14)
PAINT (5, 5), col(8), col(7)
PAINT STEP(2, 2), col(9), col(7)
PAINT (0, 0), col(10), col(7)
Show "paint in a view screen", img

Fresh img
VIEW (4, 3)-(19, 14)
LINE (0, 0)-(5, 5), col(1), B
PAINT (2, 2), CHR$(&HF0) + CHR$(&HF0) + CHR$(&H0F) + CHR$(&H0F), col(1)
Show "paint with a tile", img

Fresh img
VIEW (4, 3)-(19, 14)
LINE (0, 0)-(5, 5), col(1), B
PSET (8, 8)
PAINT (2, 2), col(2), col(1)
PAINT STEP(0, 0), col(3), col(1)
Say "paint cursor" + STR$(POINT(0)) + STR$(POINT(1))
Show "paint after pset", img

Fresh img
VIEW (4, 3)-(19, 14)
DRAW "BM2,2 C1 R5 D3 L5 U3"
Say "draw cursor" + STR$(POINT(0)) + STR$(POINT(1))
DRAW "BM+2,+2 C2 R3 E2"
Say "draw cursor" + STR$(POINT(0)) + STR$(POINT(1))
DRAW "BM9,9 C3 R2"
Say "draw cursor" + STR$(POINT(0)) + STR$(POINT(1))
Show "draw in a view", img

Fresh img
VIEW SCREEN (4, 3)-(19, 14)
DRAW "BM2,2 C1 R5 D3 L5 U3"
DRAW "BM8,8 C2 R5 D3 L5 U3"
DRAW "BM12,6 C4 R20"
Say "draw cursor" + STR$(POINT(0)) + STR$(POINT(1))
Show "draw in a view screen", img

Fresh img
VIEW (4, 3)-(19, 14)
LINE (1, 1)-(6, 5), col(1), B
DRAW "BM3,3 C2 P3,1"
DRAW "BM-2,-2 C4 R1"
Show "draw paint in a view", img

Fresh img
VIEW (5, 4)-(16, 13)
LINE (0, 0)-(3, 2), col(1), BF
PSET (1, 1), col(2)
GET (0, 0)-(3, 2), a
LINE (0, 0)-(11, 9), col(0), BF
PUT (6, 5), a
PUT (9, 7), a, PSET
PUT (-2, 8), a, _CLIP PSET
PUT (10, -1), a, _CLIP PSET
Say "put cursor" + STR$(POINT(0)) + STR$(POINT(1))
Show "get and put in a view", img

Fresh img
VIEW SCREEN (5, 4)-(16, 13)
LINE (6, 5)-(9, 7), col(1), BF
PSET (7, 6), col(2)
GET (6, 5)-(9, 7), a
Fresh img
VIEW SCREEN (5, 4)-(16, 13)
PUT (8, 8), a, PSET
Say "get cursor" + STR$(POINT(0)) + STR$(POINT(1))
Show "get and put in a view screen", img

Fresh img
VIEW (5, 4)-(16, 13)
LINE (0, 0)-(3, 2), col(1), BF
FOR k = 0 TO 4
    errn = 0
    SELECT CASE k
    CASE 0: GET (-6, 0)-(0, 2), a
    CASE 1: GET (0, 0)-(30, 2), a
    CASE 2: GET (-6, -5)-(-3, -3), a, col(3)
    CASE 3: PUT (30, 30), a
    CASE 4: PUT (-8, 0), a
    END SELECT
    Say "get put error" + STR$(k) + STR$(errn)
NEXT k

Fresh img
VIEW (5, 4)-(16, 13)
_PRINTSTRING (8, 2), "AB"
_PRINTSTRING (9, 3), "x"
COLOR col(5)
_PRINTSTRING (0, 0), "CD"
Say "printstring cursor" + STR$(POINT(0)) + STR$(POINT(1))
Show "printstring is clipped, not moved", img

Fresh img
VIEW (5, 4)-(16, 13)
_DEST _CONSOLE
Say "after view in another dest"
_DEST img
PSET (0, 0), col(1)
VIEW
PSET (0, 0), col(2)
Show "view is per image", img
SYSTEM

handler:
errn = ERR
RESUME NEXT
