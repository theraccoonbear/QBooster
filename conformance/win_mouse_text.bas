' _MOUSEX and _MOUSEY on a SCREEN 0 window give the character cell: pixels inside, on and either side of cell borders, and the last cell; input injected (docs/adr/1055-*.md), read after a _DISPLAY has shown a frame, until the release of Escape
' window
'> wait ready
'> move 1 2
'> move 7 15
'> move 8 16
'> move 43 40
'> move 638 398
'> move 639 399
'> tap Escape
$CONSOLE
DIM SHARED c AS LONG, s AS STRING
DIM k AS LONG, n AS LONG
_DISPLAY
DO WHILE _MOUSEINPUT: LOOP
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
n = 0
DO
    k = _KEYHIT
    Messages
    IF k = 0 THEN _DELAY 0.01: n = n + 1
LOOP UNTIL k = -27 OR n > 1000
_DEST _CONSOLE
PRINT "complete"; n <= 1000; c
PRINT s
SYSTEM

' Appends every queued mouse message to s (all of them came before the key read just before).
SUB Messages
    DO WHILE _MOUSEINPUT
        s = s + LTRIM$(STR$(_MOUSEX)) + "," + LTRIM$(STR$(_MOUSEY)) + " "
        c = c + 1
    LOOP
END SUB
