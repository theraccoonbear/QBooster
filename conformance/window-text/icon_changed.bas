' _ICON twice: the later icon replaces the first, and an image changed after the call leaves the icon as it was
' icon: yes
DIM scr AS LONG, big AS LONG, small AS LONG, h AS LONG, pal AS LONG
scr = _NEWIMAGE(64, 48, 32)
SCREEN scr
big = _NEWIMAGE(16, 16, 32)
FillIcon big, 3
_ICON big
_DELAY 0.2
small = _NEWIMAGE(20, 12, 32)
FillIcon small, 90
_ICON small
DumpIcon small
FillIcon small, 140
Handshake
SYSTEM

SUB DumpIcon (h AS LONG)
    DIM x AS LONG, y AS LONG, c AS LONG, w AS LONG, ht AS LONG, old AS LONG
    w = _WIDTH(h): ht = _HEIGHT(h)
    old = _SOURCE
    _SOURCE h
    OPEN "icon-expected.txt" FOR OUTPUT AS #8
    PRINT #8, LTRIM$(STR$(w)); " "; LTRIM$(STR$(ht))
    FOR y = 0 TO ht - 1
        FOR x = 0 TO w - 1
            IF _PIXELSIZE(h) = 1 THEN c = _PALETTECOLOR(POINT(x, y), h) OR &HFF000000 ELSE c = POINT(x, y)
            PRINT #8, RIGHT$("00000000" + HEX$(c), 8)
        NEXT
    NEXT
    CLOSE #8
    _SOURCE old
END SUB

SUB FillIcon (h AS LONG, seed AS LONG)
    DIM x AS LONG, y AS LONG, d AS LONG
    d = _DEST
    _DEST h
    FOR y = 0 TO _HEIGHT(h) - 1
        FOR x = 0 TO _WIDTH(h) - 1
            PSET (x, y), _RGBA32((x * 9 + seed) AND 255, (y * 7 + seed * 3) AND 255, (x * y + seed) AND 255, 255 - ((x + y) AND 63))
        NEXT
    NEXT
    _DEST d
END SUB

SUB Handshake
    DIM t AS SINGLE
    _DELAY 0.3
    OPEN "ready" FOR OUTPUT AS #9
    CLOSE #9
    t = TIMER
    DO WHILE NOT _FILEEXISTS("done") AND TIMER - t < 40
        _LIMIT 50
    LOOP
END SUB
