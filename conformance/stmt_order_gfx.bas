' The order in which qb64pe evaluates the operands of the graphics and screen statements (docs/adr/1129-operand-evaluation-order.md)
$CONSOLE:ONLY
DEFLNG A-Z
DIM SHARED lg$
ON ERROR GOTO fail
DIM a(4000) AS _UNSIGNED LONG, u(300) AS LONG
im = _NEWIMAGE(64, 64, 32): i2 = _NEWIMAGE(8, 8, 32): ip = _NEWIMAGE(32, 32, 256): it = _NEWIMAGE(80, 25, 0)
_DEST im: _SOURCE im
PSET (t(1), t(2)): l "pset"
PSET (t(1), t(2)), t(3): l "psetc"
PSET STEP(t(1), t(2)), t(3): l "psets"
PRESET (t(1), t(2)), t(3): l "preset"
LINE (t(1), t(2))-(t(3), t(4)): l "line"
LINE (t(1), t(2))-(t(3), t(4)), t(5): l "linec"
LINE (t(1), t(2))-(t(3), t(4)), t(5), BF: l "linebf"
LINE (t(1), t(2))-(t(3), t(4)), t(5), B, t(6): l "lines"
LINE -(t(1), t(2)), t(3): l "line2"
CIRCLE (t(1), t(2)), t(3): l "circle"
CIRCLE (t(1), t(2)), t(3), t(4): l "circlec"
CIRCLE (t(1), t(2)), t(3), t(4), t(5), t(6), t(7): l "circle7"
CIRCLE (t(1), t(2)), t(3), , , , t(4): l "circlea"
PAINT (t(1), t(2)), t(3): l "paint"
PAINT (t(1), t(2)), t(3), t(4): l "paintb"
PAINT (t(1), t(2)), s$(3, "ab"), t(4): l "paintt"
PAINT (t(1), t(2)), s$(3, "ab"), t(4), s$(5, "cd"): l "paintt5"
COLOR t(1), t(2): l "color"
_PRINTSTRING (t(1), t(2)), s$(3, "x"): l "printstring"
_PRINTSTRING (t(1), t(2)), s$(3, "x"), t(4) * 0 + im: l "printstringi"
_PUTIMAGE (t(1), t(2)): l "putimage"
_PUTIMAGE (t(1), t(2)), i2 + 0 * t(3), im + 0 * t(4): l "putimage2"
_PUTIMAGE (t(1), t(2))-(t(3), t(4)), i2 + 0 * t(5), im + 0 * t(6): l "putimage4"
_PUTIMAGE (t(1), t(2)), i2 + 0 * t(3), im + 0 * t(4), (t(5), t(6)): l "putimages"
_PUTIMAGE (t(1), t(2))-(t(3), t(4)), i2 + 0 * t(5), im + 0 * t(6), (t(7), t(8))-(t(9), t(10)): l "putimage8"
_PUTIMAGE , i2 + 0 * t(1), im + 0 * t(2): l "putimageh"
VIEW (t(1), t(2))-(t(3), t(4)): l "view"
VIEW (t(1), t(2))-(t(3), t(4)), t(5), t(6): l "view6"
VIEW SCREEN(t(1), t(2))-(t(3), t(4)), t(5), t(6): l "views"
VIEW: l "view0"
WINDOW (t(1), t(2))-(t(3), t(4)): l "window"
WINDOW SCREEN(t(1), t(2))-(t(3), t(4)): l "windows"
WINDOW: l "window0"
CLS t(0), t(5): l "cls"
LOCATE t(1), t(2): l "locate"
VIEW PRINT t(1) TO t(3): l "viewprint"
VIEW PRINT: l "viewprint0"
GET (t(1), t(2))-(t(3), t(4)), a(0): l "gget"
GET (t(1), t(2))-(t(3), t(4)), a(t(5)): l "ggete"
PUT (t(1), t(2)), a(t(3)), PSET: l "gput"
PUT (t(1), t(2)), a(t(3)), _CLIP PSET, t(4): l "gputm"
im = ip: _DEST im: PALETTE t(1), t(2): l "pal"
_COPYPALETTE ip + 0 * t(1), ip + 0 * t(2): l "copypalette"
PALETTE USING u(t(1)): l "paletteu"
_MAPUNICODE t(65) TO t(66): l "mapunicode"
im = it: _DEST im: LOCATE t(1), t(2), t(0), t(4), t(5): l "text"
LOCATE , t(2), t(0): l "locate3"
COLOR t(1), t(2), t(3): l "color3"
WIDTH t(40), t(25): l "widthi"
DRAW s$(1, "u1") + s$(2, "d1"): l "drawn"
SCREEN t(7), t(1), t(2), t(3): l "screen"
SYSTEM
fail:
_DEST _CONSOLE: PRINT "error"; ERR;: _DEST im: RESUME NEXT
SUB l (n$)
    SHARED im AS LONG
    _DEST _CONSOLE: PRINT n$; ":"; lg$: _DEST im
    lg$ = ""
END SUB
FUNCTION t (n)
    lg$ = lg$ + STR$(n)
    t = n
END FUNCTION
FUNCTION s$ (n, a$)
    lg$ = lg$ + STR$(n)
    s$ = a$
END FUNCTION
