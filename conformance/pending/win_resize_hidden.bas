' $RESIZE:ON under $SCREENHIDE: no size is reported and no event comes until _SCREENSHOW opens the window; the statement raises no error there
' window
$CONSOLE
$SCREENHIDE
$RESIZE:ON
ON ERROR GOTO oops
_DEST _CONSOLE
Show "start"
SCREEN _NEWIMAGE(320, 200, 32)
_DEST _CONSOLE
_DELAY 0.3
Show "screen"
_RESIZE OFF: _RESIZE ON, _SMOOTH: _RESIZE ON
Show "statements"
_SCREENSHOW
WaitSize 320, 200
Show "shown"
SYSTEM
oops:
PRINT "error"; ERR
RESUME NEXT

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
