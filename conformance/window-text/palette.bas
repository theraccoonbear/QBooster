' A text page in a window through a changed palette: PALETTE attribute, colour (the 64-colour EGA entries) and _PALETTECOLOR with a 32-bit colour (docs/adr/1655-*.md)
' args: ega|rgb
SCREEN 0
a$ = COMMAND$
IF a$ = "ega" THEN
    PALETTE 1, 4
    PALETTE 2, 63
    PALETTE 0, 9
ELSE
    _PALETTECOLOR 1, _RGB32(255, 0, 255)
    _PALETTECOLOR 2, _RGB32(10, 200, 90)
    _PALETTECOLOR 0, _RGB32(30, 30, 80)
END IF
FOR f = 0 TO 15
    COLOR f, f MOD 8
    PRINT "colour"; f
NEXT f
_DELAY 0.3
OPEN "ready" FOR OUTPUT AS #9
CLOSE #9
t! = TIMER
DO WHILE NOT _FILEEXISTS("done") AND TIMER - t! < 40
    _LIMIT 50
LOOP
SYSTEM
