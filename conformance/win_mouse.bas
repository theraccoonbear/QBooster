' _MOUSEINPUT messages from pointer moves, button presses and releases and the wheel: each message's _MOUSEX, _MOUSEY, _MOUSEBUTTON(1) to (4) and _MOUSEWHEEL; buttons 2 and 3 are swapped; a move outside the screen is clamped to its edge; input injected (docs/adr/1055-*.md), read until the release of Escape
' window
'> wait ready
'> move 10 5
'> press 1
'> move 20 30
'> release 1
'> press 3
'> release 3
'> press 2
'> move 80 60
'> release 2
'> move 63 47
'> press 1
'> press 3
'> release 1
'> release 3
'> click 4
'> click 5
'> click 6
'> click 7
'> move 1 2
'> tap Escape
$CONSOLE
DIM SHARED c AS LONG, s AS STRING
DIM k AS LONG, n AS LONG
SCREEN _NEWIMAGE(64, 48, 32)
DO WHILE _MOUSEX = -1 AND n < 500: _DELAY 0.01: n = n + 1: LOOP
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
        s = s + LTRIM$(STR$(_MOUSEX)) + "," + LTRIM$(STR$(_MOUSEY)) + ","
        s = s + LTRIM$(STR$(-_MOUSEBUTTON(1))) + LTRIM$(STR$(-_MOUSEBUTTON(2))) + LTRIM$(STR$(-_MOUSEBUTTON(3))) + LTRIM$(STR$(-_MOUSEBUTTON(4)))
        s = s + "," + LTRIM$(STR$(_MOUSEWHEEL)) + " "
        c = c + 1
        IF c MOD 6 = 0 THEN s = s + CHR$(10)
    LOOP
END SUB
