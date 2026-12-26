' VIEW and WINDOW on the palette images of every SCREEN mode (1, 2, 7 to 13), on _NEWIMAGE 256 and 13 images: PSET, LINE, LINE BF, CIRCLE with each mode's aspect, PAINT, POINT, a fill and a border colour, VIEW SCREEN, WINDOW and WINDOW SCREEN, GET and PUT
$CONSOLE:ONLY
DIM SHARED errn AS LONG
DIM k AS LONG, m AS LONG, img AS LONG
DIM SHARED x0 AS LONG, y0 AS LONG
DIM a(500) AS INTEGER
ON ERROR GOTO handler

SUB Say (s AS STRING)
    DIM d AS LONG
    d = _DEST
    _DEST _CONSOLE
    PRINT s
    _DEST d
END SUB

' the region around the viewport, read with the viewport and window removed
SUB Dump (title AS STRING, im AS LONG)
    DIM x AS LONG, y AS LONG, s AS STRING, v AS LONG, d AS LONG, sr AS LONG, n AS LONG, sum AS LONG, c AS LONG
    d = _DEST: sr = _SOURCE
    c = _COPYIMAGE(im)
    _DEST c
    VIEW
    WINDOW
    _SOURCE c
    FOR y = 0 TO _HEIGHT(c) - 1
        FOR x = 0 TO _WIDTH(c) - 1
            v = POINT(x, y)
            IF v <> 0 THEN n = n + 1: sum = (sum * 31 + x * 7 + y * 3 + v) AND &HFFFFFF
        NEXT x
    NEXT y
    _DEST _CONSOLE
    PRINT title; " pixels"; n; " sum"; sum
    FOR y = y0 TO y0 + 21
        s = ""
        FOR x = x0 TO x0 + 49
            v = POINT(x, y)
            IF v = 0 THEN s = s + "." ELSE s = s + MID$("0123456789ABCDEF", (v AND 15) + 1, 1)
        NEXT x
        PRINT s
    NEXT y
    _SOURCE sr
    _DEST d
    _FREEIMAGE c
END SUB

SUB Scene (title AS STRING, im AS LONG, mx AS LONG)
    DIM c1 AS LONG, c2 AS LONG, c3 AS LONG
    c1 = 1: c2 = mx: c3 = mx \ 2
    IF c3 = 0 THEN c3 = 1
    CLS
    VIEW (20, 10)-(59, 29)
    PSET (0, 0), c1
    PSET (39, 19), c2
    PSET (40, 20), c3
    LINE (-5, 5)-(45, 5), c3
    LINE (5, 2)-(15, 8), c2, B
    LINE (30, 12)-(38, 18), c1, BF
    CIRCLE (20, 10), 8, c2
    CIRCLE (36, 4), 6, c1, 0, 4
    PAINT (20, 10), c3, c2
    PSET (2, 2)
    LINE -STEP(3, 3), c1
    Say title + " point" + STR$(POINT(0, 0)) + STR$(POINT(39, 19)) + STR$(POINT(40, 20)) + STR$(POINT(20, 2)) + STR$(POINT(0)) + STR$(POINT(1))
    Dump title, im
    CLS
    VIEW SCREEN (20, 10)-(59, 29)
    LINE (0, 0)-(79, 39), c1, B
    LINE (20, 10)-(59, 29), c3, B
    CIRCLE (40, 20), 12, c2
    PAINT (40, 20), c1, c2
    PSET (60, 30), c2
    Dump title + " view screen", im
    CLS
    VIEW (20, 10)-(59, 29), c3, c2
    WINDOW (0, 0)-(1, 1)
    PSET (0, 0), c1
    PSET (1, 1), c1
    PSET (.5, .5), c2
    CIRCLE (.5, .5), .25, c1
    LINE (.1, .9)-(.9, .6), c2, BF
    Say title + " pmap" + STR$(PMAP(.5, 0)) + STR$(PMAP(.5, 1)) + STR$(PMAP(.5, 2)) + STR$(PMAP(20, 3))
    Dump title + " window", im
    CLS
    WINDOW SCREEN (-10, -10)-(10, 10)
    PSET (0, 0), c1
    CIRCLE (0, 0), 5, c2
    LINE (-10, -10)-(10, 10), c3
    Dump title + " window screen", im
    VIEW
    WINDOW
    CLS
End SUB

x0 = 14: y0 = 4
FOR k = 0 TO 8
    SELECT CASE k
    CASE 0: m = 1
    CASE 1: m = 2
    CASE 2: m = 7
    CASE 3: m = 8
    CASE 4: m = 9
    CASE 5: m = 10
    CASE 6: m = 11
    CASE 7: m = 12
    CASE 8: m = 13
    END SELECT
    SCREEN m
    SELECT CASE m
    CASE 1, 10: Scene "mode" + STR$(m), 0, 3
    CASE 2, 11: Scene "mode" + STR$(m), 0, 1
    CASE ELSE: Scene "mode" + STR$(m), 0, 15
    END SELECT
NEXT k

img = _NEWIMAGE(100, 60, 256)
_DEST img: _SOURCE img
Scene "image 256", img, 15
img = _NEWIMAGE(100, 60, 13)
_DEST img: _SOURCE img
Scene "image 13", img, 15
img = _NEWIMAGE(100, 60, 12)
_DEST img: _SOURCE img
Scene "image 12", img, 15
img = _NEWIMAGE(100, 60, 2)
_DEST img: _SOURCE img
Scene "image 2", img, 1
img = _NEWIMAGE(100, 60, 1)
_DEST img: _SOURCE img
Scene "image 1", img, 3
_DEST _CONSOLE
Say "get and put"
SCREEN 13
VIEW (10, 10)-(100, 60)
LINE (0, 0)-(9, 9), 4, BF
LINE (2, 2)-(5, 5), 9, BF
GET (0, 0)-(9, 9), a
PUT (20, 20), a, PSET
PUT (40, 10), a, XOR
PUT (60, 30), a, PRESET
PUT (80, 40), a, OR
PUT (30, -3), a, _CLIP PSET
Dump "get and put 13", 0
SCREEN 7
VIEW (10, 10)-(100, 60)
LINE (0, 0)-(9, 9), 4, BF
LINE (2, 2)-(5, 5), 9, BF
GET (0, 0)-(9, 9), a
PUT (20, 20), a, PSET
PUT (40, 10), a, XOR
PUT (60, 30), a, PRESET
Dump "get and put 7", 0
SYSTEM

handler:
errn = ERR
RESUME NEXT
