' VIEW on a 32-bit image: the viewport clips and moves the origin (PSET, LINE, LINE BF, POINT), VIEW SCREEN clips without moving it, fill and border colours, reversed corners, no arguments, the cursor (STEP, POINT(0) to POINT(3)), CLS inside a viewport, the range errors
$CONSOLE:ONLY
DIM SHARED errn AS LONG
DIM img AS LONG, k AS LONG, bg AS _UNSIGNED LONG
DIM SHARED col(15) AS _UNSIGNED LONG
bg = _RGB32(0, 0, 0)
FOR k = 1 TO 15: col(k) = _RGB32(0, 0, k * 16): NEXT k
ON ERROR GOTO handler

SUB Show (title AS STRING, img AS LONG)
    DIM c AS LONG, x AS LONG, y AS LONG, s AS STRING, v AS _UNSIGNED LONG, d AS LONG, sr AS LONG, k AS LONG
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
    LINE (0, 0)-(19, 15), _RGB32(0, 0, 0), BF
    _DEST d
END SUB

SUB Say (s AS STRING)
    DIM d AS LONG
    d = _DEST
    _DEST _CONSOLE
    PRINT s
    _DEST d
END SUB

img = _NEWIMAGE(20, 16, 32)
_DEST img: _SOURCE img: _DONTBLEND
Fresh img

VIEW (4, 3)-(15, 7)
PSET (0, 0), col(1)
PSET (11, 4), col(2)
PSET (12, 4), col(3)
PSET (-1, 0), col(4)
PSET (5, -1), col(5)
LINE (-5, -5)-(30, 20), col(6)
LINE (0, 4)-(11, 4), col(7)
Show "view clips and moves the origin", img

Fresh img
VIEW (4, 3)-(15, 7)
LINE (2, 1)-(8, 3), col(8), BF
LINE (9, 3)-(30, 9), col(9), B
LINE (-3, -3)-(1, 1), col(10), BF
Show "boxes", img

Fresh img
VIEW SCREEN (4, 3)-(15, 7)
PSET (0, 0), col(1)
PSET (5, 4), col(2)
PSET (15, 7), col(3)
PSET (16, 7), col(4)
LINE (0, 0)-(19, 15), col(5)
Show "view screen", img

Fresh img
VIEW SCREEN (4, 3)-(15, 7)
LINE (2, 1)-(8, 5), col(6), BF
Show "view screen box", img

Fresh img
VIEW (15, 7)-(4, 3)
PSET (0, 0), col(1)
LINE (1, 1)-(3, 3), col(2), BF
Show "reversed corners", img

Fresh img
VIEW (5, 3)-(14, 6), col(3), col(4)
PSET (0, 0), col(1)
Show "fill and border", img

Fresh img
VIEW (5, 3)-(14, 6), , col(4)
PSET (0, 0), col(1)
Show "border only", img

Fresh img
VIEW SCREEN (5, 3)-(14, 6), col(5)
PSET (0, 0), col(1)
Show "fill only on view screen", img

Fresh img
VIEW (0, 0)-(5, 5), col(6), col(7)
Show "border at the image edge", img

Fresh img
VIEW (4, 3)-(15, 7)
VIEW
PSET (0, 0), col(1)
PSET (19, 15), col(2)
Show "no arguments", img

Fresh img
VIEW (4, 3)-(15, 7)
VIEW (2, 2)-(5, 5)
PSET (0, 0), col(3)
Show "a second view replaces the first", img

Fresh img
VIEW (4, 3)-(15, 7)
PSET (2, 2), col(1)
PSET STEP(3, 0), col(2)
PSET STEP(0, 2), col(3)
LINE -(8, 0), col(4)
LINE -STEP(0, 2), col(5)
Say "cursor" + STR$(POINT(0)) + STR$(POINT(1)) + STR$(POINT(2)) + STR$(POINT(3))
Say "point in view" + STR$(POINT(2, 2)) + STR$(POINT(5, 2)) + STR$(POINT(0, 0) = col(4)) + STR$(POINT(12, 0)) + STR$(POINT(-1, 0)) + STR$(POINT(0, 5)) + STR$(POINT(0, 4))
Show "cursor in a view", img

Fresh img
LINE (0, 0)-(19, 15), col(5), BF
VIEW (4, 3)-(15, 7)
CLS
Say "after cls" + STR$(POINT(0)) + STR$(POINT(1)) + STR$(POINT(2)) + STR$(POINT(3))
Show "cls clears the view", img

LINE (0, 0)-(19, 15), col(5), BF
CLS 1
Say "after cls 1" + STR$(POINT(0)) + STR$(POINT(1))
Show "cls 1 clears the view", img

LINE (0, 0)-(19, 15), col(5), BF
CLS 0
Say "after cls 0" + STR$(POINT(0)) + STR$(POINT(1))
Show "cls 0 clears the image", img

LINE (0, 0)-(19, 15), col(5), BF
CLS 2
Show "cls 2 leaves the view", img

Fresh img
VIEW SCREEN (4, 3)-(15, 7)
LINE (0, 0)-(19, 15), col(5), BF
CLS , col(6)
Show "cls on a view screen with a colour", img

Say "errors"
VIEW
FOR k = 0 TO 7
    errn = 0
    SELECT CASE k
    CASE 0: VIEW (0, 0)-(20, 3)
    CASE 1: VIEW (0, 0)-(3, 16)
    CASE 2: VIEW (-1, 0)-(3, 3)
    CASE 3: VIEW (0, -1)-(3, 3)
    CASE 4: VIEW (20, 0)-(3, 3)
    CASE 5: VIEW (0, 0)-(3, -2)
    CASE 6: VIEW (0, 0)-(19, 15)
    CASE 7: VIEW (3.5, 2.5)-(9.5, 5.5)
    END SELECT
    Say "view" + STR$(k) + " error" + STR$(errn)
NEXT k
VIEW
PSET (1, 1), col(1)
Show "after the errors", img
SYSTEM

handler:
errn = ERR
RESUME NEXT
