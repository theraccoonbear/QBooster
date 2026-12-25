' SCREEN with each graphics mode (1, 2, 7 to 13): size, font, colours, palette, what a repeated SCREEN keeps, the invalid modes (3 to 6, 14 and above, a freed or unknown handle), the destination and source it sets
$CONSOLE:ONLY
DIM SHARED k AS INTEGER, m AS INTEGER, saved AS LONG, skip AS INTEGER
DIM modes(7) AS INTEGER

SUB Show (title AS STRING)
    DIM d AS LONG, s AS STRING, i AS INTEGER, v AS LONG, w AS LONG, r AS LONG
    d = _DEST: v = _DISPLAY: w = _DEST: r = _SOURCE
    _DEST _CONSOLE
    s = ""
    FOR i = skip TO 5
        s = s + " " + HEX$(_PALETTECOLOR(i, v))
    NEXT i
    s = s + " " + HEX$(_PALETTECOLOR(15, v))
    PRINT title; _WIDTH(v); _HEIGHT(v); _FONT(v); _DEFAULTCOLOR(v); _BACKGROUNDCOLOR(v); (w = v); (r = v); s
    _DEST d
END SUB

ON ERROR GOTO handler
modes(0) = 1: modes(1) = 2: modes(2) = 7: modes(3) = 8: modes(4) = 9: modes(5) = 10: modes(6) = 11: modes(7) = 12
FOR k = 0 TO 7
    m = modes(k)
    skip = 0
    IF m = 10 THEN skip = 4
    SCREEN m
    Show "mode" + STR$(m)
    PSET (3, 4), 1
    SCREEN m
    _SOURCE _DISPLAY
    _DEST _CONSOLE
    PRINT "kept"; POINT(3, 4)
    _DEST _DISPLAY
    SCREEN m, , 0, 0
    _SOURCE _DISPLAY
    _DEST _CONSOLE
    PRINT "kept again"; POINT(3, 4)
NEXT k
SCREEN 13
Show "mode 13"
_DEST _CONSOLE
PRINT "invalid"
SCREEN 3
SCREEN 4
SCREEN 5
SCREEN 6
SCREEN 14
SCREEN 100
SCREEN -9999
SCREEN -1
SCREEN 7
Show "after"
_DEST _CONSOLE
PRINT "done"
SYSTEM

handler:
saved = _DEST
_DEST _CONSOLE
PRINT "error"; ERR
_DEST saved
RESUME NEXT
