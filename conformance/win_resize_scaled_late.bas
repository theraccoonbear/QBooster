' _RESIZE ON, _STRETCH in a window that was enlarged before it: the window gets the screen's shape and the screen fills it; _RESIZE ON then leaves the window's size and ends the scaling; input injected (docs/adr/1055-*.md)
' window
'> wait ready
'> resize 640 480
$CONSOLE
$RESIZE:ON
SCREEN _NEWIMAGE(320, 200, 32)
_DEST _CONSOLE
WaitSize 320, 200: Show "start"
MakeFile "ready": WaitSize 640, 480: Show "resized"
_RESIZE ON, _STRETCH
_DELAY 0.5: Show "stretch"
_RESIZE ON
_DELAY 0.5: Show "on"
SYSTEM

' Waits, at most 5 s, until the size last reported is w by h, then a moment longer for its event.
SUB WaitSize (w AS LONG, h AS LONG)
    DIM n AS LONG
    DO WHILE (_RESIZEWIDTH <> w OR _RESIZEHEIGHT <> h) AND n < 500: _DELAY 0.01: n = n + 1: LOOP
    IF n >= 500 THEN PRINT "no size"; w; h; "but"; _RESIZEWIDTH; _RESIZEHEIGHT
    _DELAY 0.2
END SUB

SUB Show (t AS STRING)
    PRINT t; _RESIZE; _RESIZE; _RESIZEWIDTH; _RESIZEHEIGHT; "scaled"; _SCALEDWIDTH; _SCALEDHEIGHT
END SUB

SUB MakeFile (f AS STRING)
    OPEN f FOR OUTPUT AS #1: CLOSE #1
END SUB
