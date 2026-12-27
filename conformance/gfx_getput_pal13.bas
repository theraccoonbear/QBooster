' GET and PUT with coordinates on 8-bit images (_NEWIMAGE 13 and 256): array forms (name, name(), element), STEP, swapped corners, off-image colour, every PUT verb, _CLIP, colour left out, the graphics cursor, error 5 cases
$CONSOLE:ONLY
DEFINT A-Z
DIM a(100) AS INTEGER, l(40) AS LONG, b(3) AS INTEGER
ON ERROR GOTO handler
img& = _NEWIMAGE(20, 20, 13)
_DEST img&: _SOURCE img&
PSET (1, 1), 5: PSET (2, 1), 6: PSET (3, 2), 7: PSET (4, 2), 200
GET (1, 1)-(4, 2), a
_DEST _CONSOLE
PRINT "name:"; : dump a(), 0, 5
GET (4, 2)-(1, 1), a()
PRINT "swapped:"; : dump a(), 0, 5
GET (1, 1)-(4, 2), a(10)
PRINT "element:"; : dump a(), 10, 15
GET STEP(0, 0)-STEP(1, 1), a(20)
PRINT "step:"; : dump a(), 20, 24
_DEST img&: c0 = POINT(0): c1 = POINT(1): _DEST _CONSOLE
PRINT "cursor after GET"; c0; c1
GET (-1, -1)-(1, 1), a(30), 9
PRINT "off image:"; : dump a(), 30, 36
GET (18, 18)-(21, 19), a(40), 300
PRINT "off image colour masked:"; : dump a(), 40, 45
GET (1, 1)-(4, 2), l
PRINT "long:"; : FOR i = 0 TO 2: PRINT " "; HEX$(l(i));: NEXT: PRINT
PRINT "off image without colour"
GET (-1, 0)-(2, 1), a(50)
PRINT "array too small"
GET (0, 0)-(3, 3), b
PRINT "element too late"
GET (0, 0)-(1, 1), a(99)
_DEST img&
PUT (10, 10), a, PSET
_DEST _CONSOLE: PRINT "PSET": show img&, 9, 9, 6, 3
_DEST img&: PUT (10, 10), a(): _DEST _CONSOLE
PRINT "default (XOR)": show img&, 9, 9, 6, 3
_DEST img&: LINE (9, 9)-(15, 12), 3, BF: PUT (10, 10), a, AND: _DEST _CONSOLE
PRINT "AND": show img&, 9, 9, 6, 3
_DEST img&: LINE (9, 9)-(15, 12), 8, BF: PUT (10, 10), a, OR: _DEST _CONSOLE
PRINT "OR": show img&, 9, 9, 6, 3
_DEST img&: PUT (10, 10), a, XOR: _DEST _CONSOLE
PRINT "XOR": show img&, 9, 9, 6, 3
_DEST img&: PUT (10, 10), a, PRESET: _DEST _CONSOLE
PRINT "PRESET": show img&, 9, 9, 6, 3
_DEST img&: LINE (0, 0)-(19, 19), 0, BF:PUT (10, 10), a(10), _CLIP PSET, 6: _DEST _CONSOLE
PRINT "_CLIP PSET, colour left out": show img&, 9, 9, 6, 3
_DEST img&: LINE (0, 0)-(19, 19), 0, BF:PUT (18, 18), a, _CLIP: _DEST _CONSOLE
PRINT "_CLIP off the edge": show img&, 16, 16, 4, 4
_DEST img&: LINE (0, 0)-(19, 19), 0, BF:LINE (9, 9)-(15, 12), 1, BF: PUT (10, 10), a, , 0: _DEST _CONSOLE
PRINT "default verb, colour left out": show img&, 9, 9, 6, 3
_DEST img&: LINE (0, 0)-(19, 19), 0, BF:PUT (-2, -1), a(30), _CLIP, 9: _DEST _CONSOLE
PRINT "_CLIP, colour left out": show img&, 0, 0, 3, 3
_DEST img&: LINE (0, 0)-(19, 19), 0, BF:PSET (5, 5): PUT STEP(1, 1), a, PSET: c0 = POINT(0): c1 = POINT(1): _DEST _CONSOLE
PRINT "STEP": show img&, 5, 5, 6, 3
PRINT "cursor after PUT STEP"; c0; c1
_DEST img&: PUT (1, 1), a, PSET: c0 = POINT(0): c1 = POINT(1): _DEST _CONSOLE
PRINT "cursor after PUT"; c0; c1
PRINT "off image without _CLIP"
_DEST img&: PUT (18, 18), a: _DEST _CONSOLE
PRINT "width not a multiple of 8"
a(60) = 12: a(61) = 1
_DEST img&: PUT (0, 0), a(60): _DEST _CONSOLE
PRINT "array too small for its size"
a(98) = 64: a(99) = 2
_DEST img&: PUT (0, 0), a(98): _DEST _CONSOLE
PRINT "fewer than 4 bytes"
_DEST img&: PUT (0, 0), a(100): _DEST _CONSOLE
k& = _NEWIMAGE(8, 4, 256)
_DEST k&: _SOURCE k&
FOR x = 0 TO 7: PSET (x, x \ 2), x * 30 + 10: NEXT
GET (0, 0)-(7, 3), a
LINE (0, 0)-(7, 3), 0, BF: PUT (0, 0), a, PSET
_DEST _CONSOLE
PRINT "mode 256:"; : dump a(), 0, 4
show k&, 0, 0, 8, 4
SYSTEM

handler:
_DEST _CONSOLE
PRINT "error"; ERR
RESUME NEXT

SUB dump (arr() AS INTEGER, f, t)
    FOR i = f TO t: PRINT " "; HEX$(arr(i));: NEXT
    PRINT
END SUB

SUB show (h&, x0, y0, w, ht)
    s& = _SOURCE
    _SOURCE h&
    FOR y = y0 TO y0 + ht - 1
        FOR x = x0 TO x0 + w - 1: PRINT RIGHT$("   " + LTRIM$(STR$(POINT(x, y))), 4);: NEXT
        PRINT
    NEXT
    _SOURCE s&
END SUB
