' $RESIZE:ON and _FULLSCREEN: entering and leaving full screen raise _RESIZE with the display's size and the screen's; _SCALEDWIDTH and _SCALEDHEIGHT are the picture's
' window
$CONSOLE
$RESIZE:ON
SCREEN _NEWIMAGE(320, 200, 32)
_DEST _CONSOLE
WaitSize 320, 200: Show "start"
_FULLSCREEN _STRETCH
WaitSize 1280, 1024: Show "stretch"
_FULLSCREEN _SQUAREPIXELS
_DELAY 0.5: Show "square pixels"
_FULLSCREEN _OFF
WaitSize 320, 200: Show "off"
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
