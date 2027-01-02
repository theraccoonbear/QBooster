' _RESIZE ON, _STRETCH in a window whose user moved its lower edge alone: the width follows the height; in one that differs from the screen's shape by less than a pixel: an event with the same size; input injected (docs/adr/1055-*.md)
' window
'> wait lower
'> resize 320 300
'> wait near
'> resize 333 208
$CONSOLE
$RESIZE:ON
SCREEN _NEWIMAGE(320, 200, 32)
_DEST _CONSOLE
WaitSize 320, 200: Show "start"
MakeFile "lower": WaitSize 320, 300: Show "lower edge"
_RESIZE ON, _STRETCH
_DELAY 0.5: Show "stretch"
_RESIZE ON
MakeFile "near": WaitSize 333, 208: Show "near"
_RESIZE ON, _STRETCH
_DELAY 0.5: Show "stretch"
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
