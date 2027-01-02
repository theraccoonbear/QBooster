' $RESIZE:SMOOTH and a window its user made larger and of another shape: the window gets the screen's shape and the screen fills it, filtered
' tolerance: 8
'> wait drawn
'> resize 640 300
'> tap a
$RESIZE:SMOOTH
SCREEN _NEWIMAGE(320, 200, 32)
CLS , _RGB32(0, 0, 120)
LINE (0, 0)-(319, 199), _RGB32(255, 0, 0), B
LINE (20, 20)-(59, 59), _RGB32(0, 200, 0), BF
LINE (100, 150)-(299, 51), _RGB32(255, 255, 255)
_PRINTSTRING (120, 20), "Screen"
_DELAY 0.5
OPEN "drawn" FOR OUTPUT AS #9: CLOSE #9
t! = TIMER
DO: _LIMIT 50: LOOP UNTIL _KEYHIT = -97 OR TIMER - t! > 8
_DELAY 0.7
OPEN "ready" FOR OUTPUT AS #9: CLOSE #9
t! = TIMER
DO WHILE NOT _FILEEXISTS("done") AND TIMER - t! < 40
    _LIMIT 50
LOOP
SYSTEM
