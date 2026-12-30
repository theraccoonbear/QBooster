' The window's first row and column, shown by a program's only _DISPLAY of the page, at a size other than the first window's 640 by 400: xshot must not read what was on the screen there before (docs/adr/1655-*.md)
SCREEN _NEWIMAGE(200, 120, 32)
_DISPLAY
LINE (0, 0)-(199, 119), _RGB32(10, 120, 200), BF
LINE (0, 0)-(199, 119), _RGB32(250, 220, 40), B
_DISPLAY
_DELAY 0.3
OPEN "ready" FOR OUTPUT AS #9
CLOSE #9
t! = TIMER
DO WHILE NOT _FILEEXISTS("done") AND TIMER - t! < 40
    _LIMIT 50
LOOP
SYSTEM
