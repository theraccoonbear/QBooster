' $RESIZE:ON with text screens: _RESIZEWIDTH and _RESIZEHEIGHT are pixels, not columns and rows, and the page keeps its columns and rows; input injected (docs/adr/1055-*.md)
' window
'> wait default
'> resize 800 480
'> wait image
'> resize 963 601
$CONSOLE
$RESIZE:ON
_DEST _CONSOLE
_DELAY 1: Show "default"
MakeFile "default": WaitSize 800, 480: Show "resized"
PRINT _WIDTH(0); _HEIGHT(0)
SCREEN _NEWIMAGE(50, 20, 0): _DEST _CONSOLE
WaitSize 400, 320: Show "image"
MakeFile "image": WaitSize 963, 601: Show "resized"
PRINT _WIDTH(0); _HEIGHT(0)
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
