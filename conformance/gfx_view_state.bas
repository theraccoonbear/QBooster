' The VIEW and WINDOW state of each image and page: a state per image, carried to another SCREEN page by an active page change, reset by a new SCREEN mode and kept by the same one, copied by _COPYIMAGE and not by PCOPY, reset of DRAW's angle and scale by VIEW, the cursor a VIEW leaves, text pages and images
$CONSOLE:ONLY
DIM SHARED errn AS LONG
DIM k AS LONG, a AS LONG, b AS LONG, c AS LONG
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

SUB Cursor (title AS STRING)
    Say title + STR$(POINT(0)) + STR$(POINT(1)) + STR$(POINT(2)) + STR$(POINT(3))
END SUB

' the pixels of a 32-bit image, the viewport and window of a copy removed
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

' the pixels of the current screen page, rows y0 to y0 + 7
SUB Page (title AS STRING)
    DIM x AS LONG, y AS LONG, s AS STRING, v AS LONG, c AS LONG, d AS LONG, sr AS LONG
    d = _DEST: sr = _SOURCE
    c = _COPYIMAGE(d)
    _DEST c
    VIEW
    WINDOW
    _SOURCE c
    _DEST _CONSOLE
    PRINT title
    FOR y = 0 TO 11
        s = ""
        FOR x = 0 TO 39
            v = POINT(x, y)
            IF v = 0 THEN s = s + "." ELSE s = s + MID$("0123456789ABCDEF", (v AND 15) + 1, 1)
        NEXT x
        PRINT s
    NEXT y
    _SOURCE sr
    _DEST d
    _FREEIMAGE c
END SUB

SCREEN 7
VIEW (10, 5)-(29, 10)
PSET (0, 0), 1
PSET (19, 5), 2
Page "page 0 with a view"
SCREEN 7, , 1, 0
PSET (0, 0), 3
PSET (19, 5), 4
Page "page 1 after the active page change"
SCREEN 7, , 0, 0
PSET (1, 1), 5
Page "back on page 0"
SCREEN 7, , 1, 1
PSET (2, 2), 6
Page "page 1 shown"
SCREEN 7, , 0, 1
VIEW
PSET (3, 3), 7
Page "page 0 without a view"
SCREEN 7, , 1, 1
PSET (4, 4), 8
Page "page 1 takes the page 0 state"
SCREEN 7
VIEW (10, 5)-(29, 10)
SCREEN 7
PSET (0, 0), 9
Page "the same mode keeps the view"
SCREEN 8
PSET (0, 0), 9
Page "a new mode resets the view"
SCREEN 7
WINDOW (0, 0)-(1, 1)
SCREEN 7, , 1, 0
PSET (.5, .5), 10
Page "page 1 with the window of page 0"
Say "window state" + STR$(PMAP(.5, 0)) + STR$(PMAP(.5, 1))
SCREEN 7, , 0, 0
Say "window state" + STR$(PMAP(.5, 0)) + STR$(PMAP(.5, 1))
SCREEN 13
Say "new screen" + STR$(PMAP(.5, 0)) + STR$(PMAP(.5, 1))

Say "images"
a = _NEWIMAGE(24, 18, 32)
b = _NEWIMAGE(24, 18, 32)
_DEST a: _DONTBLEND
VIEW (4, 3)-(19, 12)
WINDOW (0, 0)-(10, 10)
_DEST b: _DONTBLEND
LINE (0, 0)-(23, 17), col(0), BF
PSET (5, 5), col(1)
_DEST a
LINE (0, 0)-(23, 17), col(0), BF
PSET (5, 5), col(2)
Show "image a", a
Show "image b", b
c = _COPYIMAGE(a)
_DEST c
PSET (0, 0), col(3)
PSET (10, 10), col(4)
Show "copy of a keeps the view and window", c
_DEST a
Say "copy"
_DEST c
WINDOW
Cursor "copy after window"
_DEST a
VIEW
WINDOW
Cursor "a after view and window"
_DEST c
PSET (1, 1), col(5)
Show "copy after window removed keeps the view", c
_DEST b
Say "new image"
Say "pmap" + STR$(PMAP(5, 0)) + STR$(PMAP(5, 1))
_DEST a
Say "pmap" + STR$(PMAP(5, 0)) + STR$(PMAP(5, 1))
_DEST c
Say "pmap" + STR$(PMAP(5, 0)) + STR$(PMAP(5, 1))

Say "pcopy"
SCREEN 7
VIEW (10, 5)-(29, 10)
PSET (0, 0), 1
PCOPY 0, 1
SCREEN 7, , 1, 0
VIEW
PSET (30, 11), 2
Page "pcopy copies pixels, not the view (page 1)"
SCREEN 7, , 0, 0
Page "page 0"

Say "source"
_DEST a
VIEW (4, 3)-(19, 12)
_DEST b
VIEW
_SOURCE a
_DEST _CONSOLE
Say "read in a view" + STR$(POINT(1, 2) = col(2)) + STR$(POINT(0, 0)) + STR$(POINT(3, 3)) + STR$(POINT(16, 0))
_SOURCE b
Say "read without" + STR$(POINT(1, 2)) + STR$(POINT(0, 0)) + STR$(POINT(16, 0))
_SOURCE a
_DEST b
PSET (1, 1), col(6)
Say "dest b is not viewed" + STR$(POINT(1, 1) = col(6))

Say "draw attributes and the cursor"
SCREEN 13
DRAW "TA90 S8"
VIEW (10, 10)-(100, 60)
PSET (0, 0), 1
DRAW "R10"
Cursor "draw after view"
PSET (20, 20), 2
VIEW (30, 30)-(60, 60)
Cursor "cursor kept by a view"
PSET (0, 0), 3
Cursor "cursor kept by a view"
CLS
Cursor "cursor after cls"
VIEW
Cursor "cursor after view"
DRAW "BM+4,+0 TA90 S8 R10"
VIEW
DRAW "BM+0,+10 R10"
Page "draw and view"

Say "text pages and images"
SCREEN 0
FOR k = 0 TO 11
    errn = 0
    SELECT CASE k
    CASE 0: VIEW (1, 1)-(5, 5)
    CASE 1: VIEW
    CASE 2: VIEW (0, 0)-(79, 24)
    CASE 3: VIEW (0, 0)-(80, 24)
    CASE 4: VIEW (0, 0)-(79, 25)
    CASE 5: WINDOW (0, 0)-(10, 10)
    CASE 6: WINDOW
    CASE 7: VIEW SCREEN (1, 1)-(5, 5)
    CASE 8: PSET (1, 1)
    CASE 9: PRINT "x"
    CASE 10: VIEW (3, 3)-(1, 1)
    CASE 11: n = PMAP(1, 0)
    END SELECT
    Say "text screen" + STR$(k) + " error" + STR$(errn)
NEXT k
a = _NEWIMAGE(20, 10, 0)
_DEST a
FOR k = 0 TO 5
    errn = 0
    SELECT CASE k
    CASE 0: VIEW (1, 1)-(5, 5)
    CASE 1: VIEW (0, 0)-(20, 5)
    CASE 2: VIEW (0, 0)-(19, 9)
    CASE 3: WINDOW (0, 0)-(5, 5)
    CASE 4: VIEW
    CASE 5: n = PMAP(1, 1)
    END SELECT
    Say "text image" + STR$(k) + " error" + STR$(errn)
NEXT k
SYSTEM

handler:
errn = ERR
RESUME NEXT
