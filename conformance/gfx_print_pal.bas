' PRINT on palette images: every _NEWIMAGE mode (1, 2, 7 to 13, 256) with its font and default colours, colours masked to the mode's bits, scrolling filled with the background index, CLS 2 and VIEW PRINT rows in pixels, LOCATE, CSRLIN and POS by the font's cells; and on SCREEN 13 and SCREEN 12 pages, the SCREEN 0 page sizes they leave and a page change resetting the cursor
$CONSOLE:ONLY
DIM SHARED img AS LONG
DIM modes(9) AS INTEGER, k AS INTEGER, m AS INTEGER, r AS INTEGER, p AS INTEGER, saved AS LONG

SUB Dump (im AS LONG, title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING, sv AS LONG, ss AS LONG, c AS LONG
    sv = _DEST: ss = _SOURCE
    _SOURCE im
    _DEST _CONSOLE
    PRINT title
    FOR y = 0 TO _HEIGHT(im) - 1
        s = ""
        FOR x = 0 TO _WIDTH(im) - 1
            c = POINT(x, y)
            IF c < 10 THEN s = s + CHR$(48 + c) ELSE s = s + CHR$(55 + c MOD 36)
        NEXT x
        PRINT s
    NEXT y
    _DEST sv: _SOURCE ss
END SUB

SUB Hash (im AS LONG, title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, h AS LONG, sv AS LONG, ss AS LONG
    sv = _DEST: ss = _SOURCE
    _SOURCE im
    _DEST _CONSOLE
    PRINT title;
    FOR y = 0 TO _HEIGHT(im) - 1
        h = 0
        FOR x = 0 TO _WIDTH(im) - 1
            h = (h * 33 + POINT(x, y)) MOD 16777213
        NEXT x
        PRINT h;
    NEXT y
    PRINT
    _DEST sv: _SOURCE ss
END SUB

SUB Cursor (title AS STRING)
    DIM r AS INTEGER, p AS INTEGER
    r = CSRLIN: p = POS(0)
    _DEST _CONSOLE
    PRINT title; r; p
    _DEST img
END SUB

ON ERROR GOTO handler
modes(0) = 1: modes(1) = 2: modes(2) = 7: modes(3) = 8: modes(4) = 9
modes(5) = 10: modes(6) = 11: modes(7) = 12: modes(8) = 13: modes(9) = 256
FOR k = 0 TO 9
    m = modes(k)
    img = _NEWIMAGE(24, 48, m)
    _DEST img
    PRINT "ab"; m
    COLOR 255
    PRINT "c";
    Cursor "mode" + STR$(m)
    Hash img, "mode" + STR$(m)
    _FREEIMAGE img
NEXT k

img = _NEWIMAGE(24, 32, 13)
_DEST img
COLOR 9, 4
CLS
PRINT "xy"
FOR k = 1 TO 4
    PRINT k
NEXT k
Cursor "scrolled"
Dump img, "mode 13, scrolled over background 4"
VIEW PRINT 2 TO 3
COLOR 12, 1
PRINT "v"
PRINT "w"
PRINT "z";
CLS 2
Cursor "cls 2"
Dump img, "view print 2 to 3, cls 2"
LOCATE 1
LOCATE 4, 1
LOCATE 3, 4
LOCATE 3, 3
PRINT "q";
VIEW PRINT 0 TO 2
VIEW PRINT 1 TO 5
VIEW PRINT
Cursor "view print"
CLS 1
Cursor "cls 1"
CLS 0, 256
Dump img, "locate, cls 1"

SCREEN 13
PRINT "screen"; 13
r = CSRLIN: p = POS(0)
_DEST _CONSOLE
PRINT "screen 13"; r; p
Hash 0, "screen 13 rows"
_DEST 0
LOCATE 25, 40
PRINT "e";
r = CSRLIN: p = POS(0)
_DEST _CONSOLE
PRINT "screen 13 last cell"; r; p
SCREEN 12
PRINT "twelve"
SCREEN 12, , 1, 1
r = CSRLIN
SCREEN 12, , 0, 0
_DEST _CONSOLE
PRINT "screen 12"; r; CSRLIN
SCREEN 0
_DEST _CONSOLE
PRINT "text after 12"; _WIDTH(0); _HEIGHT(0)
SYSTEM

handler:
saved = _DEST
_DEST _CONSOLE
PRINT "error"; ERR; "line"; _ERRORLINE
_DEST saved
RESUME NEXT
