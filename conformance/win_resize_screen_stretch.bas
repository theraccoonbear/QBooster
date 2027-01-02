' $RESIZE:STRETCH: SCREEN changes to another shape, to the same shape in another size, and after a resize by the user; _RESIZE, the window's sizes, the scaled sizes and the pointer at window pixel 100, 100; input injected (docs/adr/1055-*.md)
' window
' env: QBRT_WINDOW_ENLARGE=0
'> wait m1
'> move 10 10
'> move 100 100
'> tap a
'> wait m2
'> move 10 10
'> move 100 100
'> tap a
'> wait m3
'> move 10 10
'> move 100 100
'> tap a
'> wait m4
'> move 10 10
'> move 100 100
'> tap a
'> wait m5
'> move 10 10
'> move 100 100
'> tap a
'> wait r6
'> resize 900 500
'> wait m6
'> move 10 10
'> move 100 100
'> tap a
'> wait m7
'> move 10 10
'> move 100 100
'> tap a
'> wait m8
'> move 10 10
'> move 100 100
'> tap a
$CONSOLE
$RESIZE:STRETCH
SCREEN 12: _DEST _CONSOLE: _DELAY 0.8: Show 1, "12"
SCREEN 13: _DEST _CONSOLE: _DELAY 0.8: Show 2, "13 after 12"
SCREEN _NEWIMAGE(800, 600, 32): _DEST _CONSOLE: _DELAY 0.8: Show 3, "800x600"
SCREEN _NEWIMAGE(320, 200, 32): _DEST _CONSOLE: _DELAY 0.8: Show 4, "320x200 after it"
SCREEN _NEWIMAGE(640, 400, 32): _DEST _CONSOLE: _DELAY 0.8: Show 5, "same shape"
MakeFile "r6": WaitSize 900, 562: Show 6, "user"
SCREEN _NEWIMAGE(800, 600, 32): _DEST _CONSOLE: _DELAY 0.8: Show 7, "800x600 after the user"
SCREEN 13: _DEST _CONSOLE: _DELAY 0.8: Show 8, "13 after it"
SYSTEM

' Waits, at most 5 s, until the size last reported is w by h, then a moment longer for its event.
SUB WaitSize (w AS LONG, h AS LONG)
    DIM n AS LONG
    DO WHILE (_RESIZEWIDTH <> w OR _RESIZEHEIGHT <> h) AND n < 500: _DELAY 0.01: n = n + 1: LOOP
    IF n >= 500 THEN PRINT "no size"; w; h; "but"; _RESIZEWIDTH; _RESIZEHEIGHT
    _DELAY 0.2
END SUB

SUB Show (i AS LONG, t AS STRING)
    DIM n AS LONG
    PRINT t; _RESIZE; _RESIZE; _RESIZEWIDTH; _RESIZEHEIGHT; "scaled"; _SCALEDWIDTH; _SCALEDHEIGHT;
    MakeFile "m" + LTRIM$(STR$(i))
    DO UNTIL _KEYHIT = -97 OR n > 500: _DELAY 0.01: n = n + 1: LOOP
    IF n > 500 THEN PRINT "no key";
    _DELAY 0.2
    DO WHILE _MOUSEINPUT: LOOP
    PRINT "mouse"; _MOUSEX; _MOUSEY
END SUB

SUB MakeFile (f AS STRING)
    OPEN f FOR OUTPUT AS #1: CLOSE #1
END SUB
