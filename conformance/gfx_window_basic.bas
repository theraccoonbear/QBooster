' WINDOW on a 32-bit image: y up (WINDOW) and y down (WINDOW SCREEN), negative and fractional ranges, reversed corners, PSET, LINE, LINE B and BF, STEP, POINT(x, y) and POINT(0) to POINT(3), the cursor kept across a change of window, no arguments, the range that restores the default, VIEW before and after, CLS, the errors
$CONSOLE:ONLY
DIM SHARED errn AS LONG
DIM img AS LONG, k AS LONG
DIM SHARED col(15) AS _UNSIGNED LONG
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
PSET (0, 0), col(1)
PSET (10, 10), col(2)
PSET (5, 5), col(3)
PSET (0, 10), col(4)
PSET (10, 0), col(5)
PSET (11, 11), col(6)
PSET (-1, 0), col(7)
Cursor "window cursor"
Say "point" + STR$(POINT(0, 0) = col(1)) + STR$(POINT(5, 5) = col(3)) + STR$(POINT(11, 5)) + STR$(POINT(-1, 5))
Show "window y goes up", img

Fresh img
WINDOW SCREEN (0, 0)-(10, 10)
PSET (0, 0), col(1)
PSET (10, 10), col(2)
PSET (5, 5), col(3)
PSET (0, 10), col(4)
PSET (10, 0), col(5)
Cursor "window screen cursor"
Show "window screen y goes down", img

Fresh img
WINDOW (-1, -1)-(1, 1)
PSET (0, 0), col(1)
PSET (-1, -1), col(2)
PSET (1, 1), col(3)
PSET (-.5, .5), col(4)
PSET (.5, -.5), col(5)
PSET (.04, .04), col(6)
Cursor "negative window cursor"
Show "negative range", img

Fresh img
WINDOW (10, 10)-(0, 0)
PSET (0, 0), col(1)
PSET (10, 10), col(2)
PSET (2, 3), col(3)
Show "reversed corners", img

Fresh img
WINDOW SCREEN (10, 10)-(0, 0)
PSET (0, 0), col(1)
PSET (10, 10), col(2)
PSET (2, 3), col(3)
Show "reversed corners on window screen", img

Fresh img
WINDOW (0, 0)-(100, 50)
LINE (10, 10)-(90, 40), col(1)
LINE (20, 20)-(60, 30), col(2), B
LINE (65, 5)-(95, 15), col(3), BF
LINE -(5, 45), col(4)
LINE STEP(10, 0)-STEP(10, 5), col(5)
LINE (0, 0)-(100, 50), col(6), , &HF0F0
Cursor "line cursor"
Show "lines", img

Fresh img
WINDOW (0, 0)-(100, 50)
PSET (50, 25), col(1)
PSET STEP(10, 5), col(2)
PSET STEP(-30, -10), col(3)
PSET STEP(0, 0), col(4)
Cursor "step cursor"
Show "step", img

Fresh img
PSET (6, 9), col(1)
Cursor "before window"
WINDOW (0, 0)-(100, 50)
Cursor "after window"
WINDOW SCREEN (0, 0)-(1, 1)
Cursor "after window screen"
WINDOW
Cursor "after no arguments"
WINDOW (0, 0)-(23, 17)
Cursor "after the default range"
WINDOW SCREEN (0, 0)-(23, 17)
Cursor "after the default range on window screen"
PSET (3, 4), col(2)
Show "the cursor kept across windows", img

Fresh img
WINDOW (0, 0)-(100, 50)
PSET (10, 10), col(1)
WINDOW
PSET (10, 10), col(2)
WINDOW (0, 0)-(100, 50)
WINDOW (0, 0)-(23, 17)
PSET (11, 12), col(3)
WINDOW SCREEN (0, 0)-(23, 17)
PSET (13, 12), col(4)
Show "no arguments and the default range", img

Fresh img
VIEW (4, 3)-(19, 12)
WINDOW (0, 0)-(10, 10)
PSET (0, 0), col(1)
PSET (10, 10), col(2)
PSET (5, 5), col(3)
LINE (0, 5)-(10, 5), col(4)
Cursor "view then window cursor"
Show "window after view", img

Fresh img
VIEW SCREEN (4, 3)-(19, 12)
WINDOW (0, 0)-(10, 10)
PSET (0, 0), col(1)
PSET (10, 10), col(2)
PSET (5, 5), col(3)
Show "window after view screen", img

Fresh img
VIEW SCREEN (4, 3)-(19, 12)
WINDOW SCREEN (0, 0)-(10, 10)
PSET (0, 0), col(1)
PSET (10, 10), col(2)
PSET (5, 5), col(3)
Show "window screen after view screen", img

Fresh img
WINDOW (0, 0)-(10, 10)
VIEW (4, 3)-(19, 12)
PSET (0, 0), col(1)
PSET (10, 10), col(2)
PSET (5, 5), col(3)
Show "view after window", img

Fresh img
WINDOW (0, 0)-(10, 10)
VIEW SCREEN (4, 3)-(19, 12)
PSET (0, 0), col(1)
PSET (10, 10), col(2)
PSET (5, 5), col(3)
Show "view screen after window", img

Fresh img
WINDOW (0, 0)-(10, 10)
VIEW (4, 3)-(19, 12)
VIEW
PSET (0, 0), col(1)
PSET (10, 10), col(2)
Show "window kept when the view is removed", img

Fresh img
VIEW (4, 3)-(19, 12)
WINDOW (0, 0)-(10, 10)
WINDOW
PSET (0, 0), col(1)
PSET (10, 10), col(2)
Show "view kept when the window is removed", img

Fresh img
LINE (0, 0)-(23, 17), col(5), BF
VIEW (4, 3)-(19, 12)
WINDOW (0, 0)-(10, 10)
CLS
Cursor "cls in a window"
Show "cls with a view and a window", img

LINE (0, 0)-(10, 10), col(5), BF
CLS 1
Cursor "cls 1 in a window"
Show "cls 1 with a view and a window", img

Fresh img
LINE (0, 0)-(23, 17), col(5), BF
WINDOW (2, 2)-(8, 8)
CLS
Cursor "cls in a window only"
Show "cls with a window only", img

Fresh img
LINE (0, 0)-(23, 17), col(5), BF
VIEW (4, 3)-(19, 12), col(1), col(2)
WINDOW (2, 2)-(8, 8)
VIEW (5, 4)-(10, 8), col(3), col(4)
Show "view fill uses the window rectangle", img

Say "errors"
FOR k = 0 TO 7
    errn = 0
    SELECT CASE k
    CASE 0: WINDOW (1, 1)-(1, 5)
    CASE 1: WINDOW (1, 1)-(5, 1)
    CASE 2: WINDOW SCREEN (1, 1)-(1, 5)
    CASE 3: WINDOW (1, 1)-(2, 2)
    CASE 4: WINDOW (0, 0)-(1E10, 1)
    CASE 5: WINDOW (1.5, 1.5)-(1.5, 3)
    CASE 6: WINDOW (0, 0)-(23, 17)
    CASE 7: WINDOW
    END SELECT
    Say "window" + STR$(k) + " error" + STR$(errn)
NEXT k
SYSTEM

handler:
errn = ERR
RESUME NEXT
