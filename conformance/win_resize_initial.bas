' $RESIZE:ON: the window opens at 640 by 400 without _RESIZE and its size is not reported; each SCREEN that changes the window's size raises one; text screens report pixels; a SCREEN of the same size raises none
' window
$CONSOLE
$RESIZE:ON
_DEST _CONSOLE
Show "first"
_DELAY 1: Show "default"
SCREEN _NEWIMAGE(320, 200, 32): _DEST _CONSOLE
WaitSize 320, 200: Show "32-bit"
SCREEN _NEWIMAGE(400, 240, 256): _DEST _CONSOLE
WaitSize 400, 240: Show "palette"
SCREEN _NEWIMAGE(100, 30, 0): _DEST _CONSOLE
WaitSize 800, 480: Show "text"
SCREEN 12: _DEST _CONSOLE
WaitSize 640, 480: Show "SCREEN 12"
SCREEN _NEWIMAGE(640, 480, 32): _DEST _CONSOLE
_DELAY 0.3: Show "same size"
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
