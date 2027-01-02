' a program that answers a resize with SCREEN _NEWIMAGE: of the window's size raises no _RESIZE; of another size changes the window to it and raises one; input injected (docs/adr/1055-*.md)
' window
'> wait ready
'> resize 500 300
'> wait same
'> resize 440 280
'> wait smaller
'> resize 360 220
$CONSOLE
$RESIZE:ON
SCREEN _NEWIMAGE(320, 200, 32)
_DEST _CONSOLE
WaitSize 320, 200: Show "start"
MakeFile "ready": WaitSize 500, 300: Show "resized"
SCREEN _NEWIMAGE(500, 300, 32): _DEST _CONSOLE
_DELAY 0.5: Show "same size"
MakeFile "same": WaitSize 440, 280: Show "resized"
SCREEN _NEWIMAGE(300, 200, 32): _DEST _CONSOLE
WaitSize 300, 200: Show "smaller"
MakeFile "smaller": WaitSize 360, 220: Show "resized"
SCREEN _NEWIMAGE(480, 320, 32): _DEST _CONSOLE
WaitSize 480, 320: Show "larger"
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
