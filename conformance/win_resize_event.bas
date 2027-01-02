' $RESIZE:ON and a window resized by its user: _RESIZE is -1 once for it; _RESIZEWIDTH and _RESIZEHEIGHT are the window's pixels and stay; the screen keeps its size; input injected (docs/adr/1055-*.md)
' window
'> wait settled
'> resize 500 300
$CONSOLE
$RESIZE:ON
SCREEN _NEWIMAGE(320, 200, 32)
_DEST _CONSOLE
WaitSize 320, 200
PRINT "start:"; _RESIZE; _RESIZE; _RESIZEWIDTH; _RESIZEHEIGHT
MakeFile "settled"
WaitSize 500, 300
PRINT "resized:"; _RESIZE * 10; _RESIZE; _RESIZEWIDTH; _RESIZEHEIGHT
PRINT "again:"; _RESIZE; _RESIZEWIDTH; _RESIZEHEIGHT
PRINT "screen:"; _WIDTH(0); _HEIGHT(0); "scaled:"; _SCALEDWIDTH; _SCALEDHEIGHT
SYSTEM

' Waits, at most 5 s, until the size last reported is w by h, then a moment longer for its event.
SUB WaitSize (w AS LONG, h AS LONG)
    DIM n AS LONG
    DO WHILE (_RESIZEWIDTH <> w OR _RESIZEHEIGHT <> h) AND n < 500: _DELAY 0.01: n = n + 1: LOOP
    IF n >= 500 THEN PRINT "no size"; w; h; "but"; _RESIZEWIDTH; _RESIZEHEIGHT
    _DELAY 0.2
END SUB

SUB MakeFile (f AS STRING)
    OPEN f FOR OUTPUT AS #1: CLOSE #1
END SUB
