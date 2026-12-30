' An error in the selector of ON ... GOTO and ON ... GOSUB with RESUME, which goes on at the label and does not run the ON again
$CONSOLE:ONLY
DEFLNG A-Z
DIM SHARED e(9) AS LONG, h
im = _NEWIMAGE(64, 64, 256): _DEST im: _SOURCE im
ON ERROR GOTO again
h = 99: ON e(h) + 1 GOTO a1
PSET (1, 1), 9
a1:
PSET (5, 5), 3
p "GOTO", POINT(5, 5): p "h", h
h = 99: ON e(h) + 1 GOSUB s1
p "GOSUB", POINT(6, 6): p "not run", POINT(1, 1)
h = 99: ON e(h) + 1 GOTO 40
PSET (1, 1), 9
40 LINE (7, 7)-(8, 7), 3: p "line number", POINT(7, 7): p "ERL", ERL
SYSTEM
s1:
CIRCLE (6, 6), 0, 3
RETURN
again:
d = _DEST: _DEST _CONSOLE: PRINT "error"; ERR; "line"; _ERRORLINE; "ERL"; ERL: _DEST d
h = 0
RESUME

SUB p (t$, v)
    d = _DEST: _DEST _CONSOLE: PRINT t$; v: _DEST d
END SUB
