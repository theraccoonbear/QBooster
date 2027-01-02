' _RESIZE OFF after $RESIZE:ON: _RESIZE is 0 though a resize came before it, and the window goes back to the screen's size; ON then reads the two as one event; input injected (docs/adr/1055-*.md)
' window
'> wait ready
'> resize 500 300
$CONSOLE
$RESIZE:ON
SCREEN _NEWIMAGE(320, 200, 32)
_DEST _CONSOLE
WaitSize 320, 200: Show "start"
MakeFile "ready": WaitSize 500, 300
_RESIZE OFF
WaitSize 320, 200: Show "off"
_RESIZE ON: Show "on"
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
