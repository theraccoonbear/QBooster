' PMAP(coordinate, 0 to 3) on 32-bit and palette images: no window, WINDOW, WINDOW SCREEN, a viewport, rounding, negative and fractional values, option and destination errors, the value kept by a VIEW, the SINGLE result in expressions
$CONSOLE:ONLY
DIM SHARED errn AS LONG
DIM img AS LONG, pal AS LONG, k AS LONG, n AS LONG
ON ERROR GOTO handler

SUB Row (title AS STRING, v AS SINGLE)
    DIM d AS LONG, a AS SINGLE, b AS SINGLE, c AS SINGLE, e AS SINGLE
    d = _DEST
    a = PMAP(v, 0): b = PMAP(v, 1): c = PMAP(v, 2): e = PMAP(v, 3)
    _DEST _CONSOLE
    PRINT title; a; b; c; e
    _DEST d
END SUB

SUB Say (s AS STRING)
    DIM d AS LONG
    d = _DEST
    _DEST _CONSOLE
    PRINT s
    _DEST d
END SUB

img = _NEWIMAGE(32, 20, 32)
_DEST img
Row "none 0", 0
Row "none 5", 5
Row "none 5.5", 5.5
Row "none 6.5", 6.5
Row "none -2.5", -2.5
Row "none 100", 100
Row "none 1e6", 1000000

WINDOW (0, 0)-(10, 10)
Row "w 0", 0
Row "w 5", 5
Row "w 10", 10
Row "w 2.5", 2.5
Row "w 11", 11
Row "w -3", -3
Row "w .1", .1

WINDOW SCREEN (0, 0)-(10, 10)
Row "ws 0", 0
Row "ws 5", 5
Row "ws 10", 10
Row "ws 3.3", 3.3

WINDOW (-5, -5)-(5, 5)
Row "neg 0", 0
Row "neg -5", -5
Row "neg 5", 5
Row "neg 1.5", 1.5

WINDOW (0, 0)-(1, 1)
Row "unit .5", .5
Row "unit .25", .25
Row "unit 1", 1

WINDOW (100, 50)-(0, 0)
Row "rev 100", 100
Row "rev 25", 25

WINDOW
Row "reset 7", 7

VIEW (4, 3)-(19, 12)
Row "view only 7", 7
WINDOW (0, 0)-(10, 10)
Row "view window 5", 5
Row "view window 10", 10
VIEW SCREEN (4, 3)-(19, 12)
Row "after view screen 5", 5
WINDOW SCREEN (0, 0)-(10, 10)
Row "view screen window screen 5", 5
VIEW
Row "view removed 5", 5
WINDOW
Row "all removed 5", 5

Say "expressions"
WINDOW (0, 0)-(10, 10)
DIM sx AS SINGLE
sx = PMAP(5, 0) * 2 + PMAP(5, 1)
Say STR$(sx) + STR$(PMAP(PMAP(5, 0), 2)) + STR$(PMAP(3, 3) + 1)
Say STR$(PMAP(7, 0) \ 2) + STR$(INT(PMAP(7, 1) / 3))
DIM d AS DOUBLE
d = PMAP(2, 2)
Say STR$(d)

Say "errors"
FOR k = 0 TO 7
    errn = 0
    n = 0
    SELECT CASE k
    CASE 0: n = PMAP(1, 4)
    CASE 1: n = PMAP(1, -1)
    CASE 2: n = PMAP(1, 100)
    CASE 3: n = PMAP(1, 3.4)
    CASE 4: n = PMAP(1, 3.6)
    CASE 5: n = PMAP(1, 2.5)
    CASE 6: n = PMAP(1, 1.5)
    CASE 7: n = PMAP(1, 0.5)
    END SELECT
    Say "pmap" + STR$(k) + " error" + STR$(errn) + STR$(n)
NEXT k

Say "text destination"
_DEST _CONSOLE
errn = 0: n = PMAP(1, 0): Say "console" + STR$(errn)
SCREEN 0
errn = 0: n = PMAP(1, 0): Say "screen 0" + STR$(errn)
_DEST img
errn = 0: n = PMAP(1, 0): Say "image" + STR$(errn)
pal = _NEWIMAGE(40, 20, 0)
_DEST pal
errn = 0: n = PMAP(1, 0): Say "text image" + STR$(errn)

Say "palette images and screens"
FOR k = 0 TO 8
    SELECT CASE k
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
    _DEST 0
    Row "scr" + STR$(k) + " 5", 5
    WINDOW (0, 0)-(10, 10)
    Row "scr" + STR$(k) + " window 5", 5
    Row "scr" + STR$(k) + " window 7.5", 7.5
    WINDOW SCREEN (0, 0)-(10, 10)
    Row "scr" + STR$(k) + " window screen 7.5", 7.5
    VIEW (10, 10)-(100, 80)
    Row "scr" + STR$(k) + " view 7.5", 7.5
NEXT k
pal = _NEWIMAGE(60, 40, 256)
_DEST pal
WINDOW (0, 0)-(3, 4)
Row "256 window 1", 1
pal = _NEWIMAGE(60, 40, 13)
_DEST pal
WINDOW SCREEN (0, 0)-(3, 4)
Row "13 window screen 1", 1
SYSTEM

handler:
errn = ERR
RESUME NEXT
