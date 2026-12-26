' PALETTE USING on every palette depth: INTEGER and LONG arrays, name, name() and element forms, -1 skips an entry, below -1 and out-of-range colours stop with error 5 (earlier entries kept), arrays too short, INTEGER arrays in modes 11 to 13 and 256, 32-bit, text page and console destinations, SCREEN pages sharing the palette
$CONSOLE:ONLY
DEFINT A-Z
DIM l(255) AS LONG, s(15) AS INTEGER, sh(3) AS LONG, s2(1) AS INTEGER
ON ERROR GOTO handler
FOR i = 0 TO 255: l(i) = -1: NEXT
l(1) = &H3F0000: l(2) = &H3F00: l(3) = 63: l(255) = &H10203
img& = _NEWIMAGE(4, 4, 13)
_DEST img&: PALETTE USING l: _DEST _CONSOLE
showpal img&, 6: PRINT HEX$(_PALETTECOLOR(255, img&))
l(4) = 1
_DEST img&: PALETTE USING l(0): _DEST _CONSOLE
PRINT HEX$(_PALETTECOLOR(4, img&))
PRINT "INTEGER array on 13"
_DEST img&: PALETTE USING s: _DEST _CONSOLE
DIM si(255) AS INTEGER
FOR i = 0 TO 255: si(i) = -1: NEXT
si(7) = 1
PRINT "INTEGER array of 256 on 13"
_DEST img&: PALETTE USING si: _DEST _CONSOLE
PRINT HEX$(_PALETTECOLOR(7, img&))
PRINT "too short"
_DEST img&: PALETTE USING sh: _DEST _CONSOLE
PRINT "element too late"
_DEST img&: PALETTE USING l(1): _DEST _CONSOLE
l(5) = -2: l(4) = 2
PRINT "below -1"
_DEST img&: PALETTE USING l(): _DEST _CONSOLE
showpal img&, 6
l(5) = -1: l(6) = &H400000
PRINT "colour out of range"
_DEST img&: PALETTE USING l: _DEST _CONSOLE
showpal img&, 7
l(6) = -1
k& = _NEWIMAGE(4, 4, 256)
_DEST k&: PALETTE USING l: _DEST _CONSOLE
PRINT "256:";: showpal k&, 5
PRINT "INTEGER array of 256 on 256"
_DEST k&: PALETTE USING si: _DEST _CONSOLE
RESTORE modes
FOR n = 1 TO 4
    READ m
    e& = _NEWIMAGE(4, 4, m)
    FOR i = 0 TO 15: s(i) = (15 - i) MOD 16: NEXT
    IF m = 9 THEN s(0) = 63
    s(3) = -1
    _DEST e&: PALETTE USING s: _DEST _CONSOLE
    PRINT "mode"; m; ":";: showpal e&, 16
NEXT
e& = _NEWIMAGE(4, 4, 7)
PRINT "mode 7 element too late"
_DEST e&: PALETTE USING s(1): _DEST _CONSOLE
s(1) = 16
PRINT "mode 7 colour 16"
_DEST e&: PALETTE USING s: _DEST _CONSOLE
e& = _NEWIMAGE(4, 4, 10)
s(0) = 8: s(1) = 0: s(2) = 4: s(3) = 9
PRINT "mode 10"
_DEST e&: PALETTE USING s: _DEST _CONSOLE
PRINT "mode 10:";: FOR i = 0 TO 7: PRINT _PALETTECOLOR(i, e&) AND &HFFFFFF;: NEXT: PRINT
e& = _NEWIMAGE(4, 4, 2)
s2(0) = 9: s2(1) = -1
_DEST e&: PALETTE USING s2: _DEST _CONSOLE
PRINT "mode 2:";: showpal e&, 2
FOR n = 1 TO 2
    READ m
    e& = _NEWIMAGE(4, 4, m)
    l(0) = &H3F: l(1) = &H3F00: l(2) = -1: l(3) = &H3F0000
    PRINT "mode"; m; "INTEGER"
    _DEST e&: PALETTE USING s: _DEST _CONSOLE
    _DEST e&: PALETTE USING l: _DEST _CONSOLE
    PRINT "mode"; m; ":";: showpal e&, 4
NEXT
t& = _NEWIMAGE(4, 4, 32)
PRINT "32-bit"
_DEST t&: PALETTE USING l: _DEST _CONSOLE
PRINT "text page"
_DEST 0: PALETTE USING l: _DEST _CONSOLE
PRINT "console"
PALETTE USING l
SCREEN 13
SCREEN , , 1, 0
FOR i = 0 TO 15: l(i) = i * 4: NEXT
PALETTE USING l
_DEST _CONSOLE
PRINT "page 0 after page 1:";: showpal 0, 4
SYSTEM

modes:
DATA 1,7,8,9,11,12

handler:
_DEST _CONSOLE
PRINT "error"; ERR
RESUME NEXT

SUB showpal (h&, n)
    FOR i = 0 TO n - 1: PRINT " "; HEX$(_PALETTECOLOR(i, h&));: NEXT
    PRINT
END SUB
