' $RESIZE:STRETCH and full screen in a window that its user enlarged: the window comes back at the screen's size, not at the one it had; input injected (docs/adr/1055-*.md)
' window
' env: QBRT_WINDOW_ENLARGE=0
'> wait ready
'> resize 640 400
$CONSOLE
$RESIZE:STRETCH
SCREEN _NEWIMAGE(320, 200, 32)
_DEST _CONSOLE
WaitSize 320, 200: Show "start"
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
WaitSize 640, 400: Show "enlarged"
_FULLSCREEN _SQUAREPIXELS
WaitSize 1280, 1024: Show "square pixels"
_FULLSCREEN _OFF
WaitSize 320, 200: Show "off"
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
