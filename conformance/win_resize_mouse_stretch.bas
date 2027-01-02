' $RESIZE:STRETCH: _MOUSEX and _MOUSEY in an enlarged window are the screen's pixels; input injected (docs/adr/1055-*.md)
' window
' env: QBRT_WINDOW_ENLARGE=0
'> wait first
'> move 30 50
'> tap a
'> wait large
'> resize 640 400
'> wait sized
'> move 301 151
'> tap a
'> wait far
'> move 600 350
'> tap a
$CONSOLE
$RESIZE:STRETCH
SCREEN _NEWIMAGE(320, 200, 32)
_DEST _CONSOLE
WaitSize 320, 200
MakeFile "first": WaitKey: Mouse "first"
MakeFile "large": WaitSize 640, 400: MakeFile "sized": WaitKey: Mouse "larger"
MakeFile "far": WaitKey: Mouse "far"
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

' Waits, at most 5 s, for the release of a, which the input script types once its steps before it are done.
SUB WaitKey
    DIM n AS LONG
    DO UNTIL _KEYHIT = -97 OR n > 500: _DELAY 0.01: n = n + 1: LOOP
    IF n > 500 THEN PRINT "no key"
    _DELAY 0.2
END SUB

SUB Mouse (t AS STRING)
    DO WHILE _MOUSEINPUT: LOOP
    PRINT t; _MOUSEX; _MOUSEY
END SUB
