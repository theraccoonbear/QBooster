' each form of the _RESIZE statement after ON, and a resize to twice the size: ON and a form without a first word keep the resize, and a form without a word after the comma ends the scaling; input injected (docs/adr/1055-*.md)
' window
'> wait s0
'> resize 640 400
'> tap a
'> wait s0b
'> resize 320 200
'> tap a
'> wait s1
'> resize 640 400
'> tap a
'> wait s1b
'> resize 320 200
'> tap a
'> wait s2
'> resize 640 400
'> tap a
'> wait s2b
'> resize 320 200
'> tap a
'> wait s3
'> resize 640 400
'> tap a
'> wait s3b
'> resize 320 200
'> tap a
'> wait s4
'> resize 640 400
'> tap a
'> wait s4b
'> resize 320 200
'> tap a
'> wait s5
'> resize 640 400
'> tap a
'> wait s5b
'> resize 320 200
'> tap a
'> wait s6
'> resize 640 400
'> tap a
'> wait s6b
'> resize 320 200
'> tap a
$CONSOLE
SCREEN _NEWIMAGE(320, 200, 32)
_DEST _CONSOLE
WaitSize 320, 200
_RESIZE ON
PRINT _RESIZE
_RESIZE ON: Try "ON", "s0"
_RESIZE ON, _STRETCH: Try "ON, _STRETCH", "s1"
_RESIZE ON: Try "ON", "s2"
_RESIZE ON, _SMOOTH: Try "ON, _SMOOTH", "s3"
_RESIZE , _STRETCH: Try ", _STRETCH", "s4"
_RESIZE: Try "nothing", "s5"
_RESIZE , _SMOOTH: Try ", _SMOOTH", "s6"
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

SUB Try (t AS STRING, f AS STRING)
    MakeFile f: WaitKey: Show t
    MakeFile f + "b": WaitKey
END SUB
