' POINT(0) to POINT(3): the graphics cursor of the destination (not the source) after PSET, LINE, CIRCLE and STEP on palette and 32-bit images, POINT(0) and (1) rounded half to even, (2) and (3) unrounded, a fractional or out-of-range argument, a text destination (error 5)
$CONSOLE:ONLY
DIM SHARED p(3) AS DOUBLE
ON ERROR GOTO handler
a& = _NEWIMAGE(40, 30, 13)
b& = _NEWIMAGE(40, 30, 32)
c& = _NEWIMAGE(40, 30, 12)
_DEST a&: rd: _DEST _CONSOLE: show "new 13"
_DEST b&: rd: _DEST _CONSOLE: show "new 32"
_DEST a&: PSET (2.5, 3.5), 1: rd: _DEST _CONSOLE: show "PSET 2.5 3.5"
_DEST a&: PSET (1.5, 6.25), 1: rd: _DEST _CONSOLE: show "PSET 1.5 6.25"
_DEST a&: PSET STEP(0.75, -1.5), 1: rd: _DEST _CONSOLE: show "PSET STEP"
_DEST b&: LINE (1, 2)-(10.4, 20.6), &HFFFFFFFF: rd: _DEST _CONSOLE: show "LINE 32"
_DEST c&: CIRCLE (15, 12), 5, 3: rd: _DEST _CONSOLE: show "CIRCLE 12"
_DEST c&: PSET (-3.5, 100.5): rd: _DEST _CONSOLE: show "PSET off image"
_SOURCE a&: _DEST b&: rd: _DEST _CONSOLE: _SOURCE _CONSOLE: show "dest 32, source 13"
_DEST a&: x = POINT(0.4): y = POINT(2.6): _DEST _CONSOLE: PRINT "0.4 and 2.6:"; x; y
PRINT "POINT(4)"
_DEST a&: x = POINT(4): _DEST _CONSOLE
PRINT "POINT(-1)"
_DEST a&: x = POINT(-1): _DEST _CONSOLE
PRINT "POINT(3.5)"
_DEST a&: x = POINT(3.5): _DEST _CONSOLE
PRINT "text destination"
x = POINT(0)
PRINT "text page"
_DEST 0: x = POINT(1): _DEST _CONSOLE
SYSTEM

handler:
_DEST _CONSOLE
PRINT "error"; ERR
RESUME NEXT

SUB rd
    FOR i = 0 TO 3: p(i) = POINT(i): NEXT
END SUB

SUB show (t$)
    PRINT t$; ":"; p(0); p(1); p(2); p(3)
END SUB
