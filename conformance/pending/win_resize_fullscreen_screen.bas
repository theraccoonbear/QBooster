' SCREEN during full screen: it raises no _RESIZE and leaves the window's size, _SCALEDWIDTH and _SCALEDHEIGHT are the new picture's, and the window comes back at the last screen's size
' window
$CONSOLE
$RESIZE:ON
SCREEN _NEWIMAGE(320, 200, 32)
_DEST _CONSOLE
WaitSize 320, 200: Show "start"
_FULLSCREEN _SQUAREPIXELS
WaitSize 1280, 1024: Show "square pixels"
SCREEN _NEWIMAGE(640, 480, 32): _DEST _CONSOLE
_DELAY 0.5: Show "640 by 480"
SCREEN _NEWIMAGE(200, 400, 32): _DEST _CONSOLE
_DELAY 0.5: Show "200 by 400"
_FULLSCREEN _STRETCH
_DELAY 0.5: Show "stretch"
SCREEN _NEWIMAGE(400, 300, 32): _DEST _CONSOLE
_DELAY 0.5: Show "400 by 300"
_FULLSCREEN _OFF
WaitSize 400, 300: Show "off"
_DELAY 0.5: Show "later"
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
