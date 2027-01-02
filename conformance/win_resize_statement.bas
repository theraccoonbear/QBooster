' _RESIZE ON without $RESIZE: the event of a resize before it was kept and is read then; a resize while off is undone, and its event is read after the next ON; input injected (docs/adr/1055-*.md)
' window
'> wait off
'> resize 500 300
'> tap a
'> wait on
'> resize 500 300
$CONSOLE
SCREEN _NEWIMAGE(320, 200, 32)
_DEST _CONSOLE
WaitSize 320, 200: Show "start"
_RESIZE ON: Show "on"
_RESIZE OFF: Show "off"
MakeFile "off": WaitKey
WaitSize 320, 200: Show "resized while off"
_RESIZE ON: Show "on"
MakeFile "on": WaitSize 500, 300: Show "resized while on"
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

' Waits, at most 5 s, for the release of a, which the input script types once its steps before it are done.
SUB WaitKey
    DIM n AS LONG
    DO UNTIL _KEYHIT = -97 OR n > 500: _DELAY 0.01: n = n + 1: LOOP
    IF n > 500 THEN PRINT "no key"
    _DELAY 0.2
END SUB
