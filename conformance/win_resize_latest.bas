' two resizes before a read give one _RESIZE and the latest size; a resize away and back gives one too; a resize to the size the window has gives none; reading the size does not clear _RESIZE; input injected (docs/adr/1055-*.md)
' window
'> wait two
'> resize 500 300
'> resize 420 260
'> tap a
'> wait back
'> resize 500 300
'> resize 420 260
'> tap a
'> wait same
'> resize 420 260
'> tap a
$CONSOLE
$RESIZE:ON
SCREEN _NEWIMAGE(320, 200, 32)
_DEST _CONSOLE
WaitSize 320, 200: Show "start"
MakeFile "two": WaitKey
PRINT "size"; _RESIZEWIDTH; _RESIZEHEIGHT: Show "two"
MakeFile "back": WaitKey: Show "back"
MakeFile "same": WaitKey: Show "same"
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
