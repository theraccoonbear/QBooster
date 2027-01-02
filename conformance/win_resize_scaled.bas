' $RESIZE:STRETCH: a resize that changes the window's shape is followed by one to the screen's shape, by the edge that moved more; _RESIZE reads -1 and _SCALEDWIDTH and _SCALEDHEIGHT are the window's size; input injected (docs/adr/1055-*.md)
' window
' env: QBRT_WINDOW_ENLARGE=0
'> wait s1
'> resize 480 200
'> wait s2
'> resize 480 400
'> wait s3
'> resize 400 390
'> wait s4
'> resize 410 500
'> wait s5
'> resize 501 490
$CONSOLE
$RESIZE:STRETCH
SCREEN _NEWIMAGE(320, 200, 32)
_DEST _CONSOLE
WaitSize 320, 200: Show "start"
MakeFile "s1": WaitSize 480, 300: Show "wider"
MakeFile "s2": WaitSize 640, 400: Show "taller"
MakeFile "s3": WaitSize 400, 250: Show "both, width more"
MakeFile "s4": WaitSize 800, 500: Show "both, height more"
MakeFile "s5": WaitSize 501, 313: Show "odd"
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
