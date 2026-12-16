' _DEVICEINPUT with the mouse and keys: a motion is one device 2 event with axes 1 and 2 at -1 to 1 across the screen, buttons 1 to 3 are its buttons 1 to 3 (not swapped), wheel up and down an event of -1 or 1 on wheel 3 then one of 0, buttons 6 to 8 and keys add no event; input injected (docs/adr/1055-*.md), read until the release of Escape
' window
'> wait ready
'> move 10 5
'> tap a
'> press 1
'> release 1
'> press 2
'> move 30 20
'> release 2
'> press 3
'> release 3
'> click 4
'> click 5
'> click 6
'> click 7
'> click 8
'> move 63 47
'> down Shift_L
'> up Shift_L
'> move 1 2
'> tap Escape
$CONSOLE
DIM SHARED c AS LONG, s AS STRING
DIM k AS LONG, n AS LONG
SCREEN _NEWIMAGE(64, 48, 32)
DO WHILE _MOUSEX = -1 AND n < 500: _DELAY 0.01: n = n + 1: LOOP
' The first frame qb64pe shows can be SCREEN 0's: the axes scale by the size of the last screen shown, so this one has to be on show first.
_DELAY 0.5
DO WHILE _DEVICEINPUT: LOOP
n = 0
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
DO
    k = _KEYHIT
    Events
    IF k = 0 THEN _DELAY 0.01: n = n + 1
LOOP UNTIL k = -27 OR n > 1000
_DEST _CONSOLE
PRINT "complete"; n <= 1000; c
PRINT s
SYSTEM

' Appends every queued device event to s (all of them came before the key read just before).
SUB Events
    DIM d AS LONG, i AS LONG
    DO
        d = _DEVICEINPUT
        IF d = 0 THEN EXIT DO
        c = c + 1
        s = s + LTRIM$(STR$(d)) + ":"
        FOR i = 1 TO _LASTBUTTON(d)
            IF _BUTTON(i) THEN s = s + "b" + LTRIM$(STR$(i))
        NEXT
        FOR i = 1 TO _LASTAXIS(d)
            s = s + "," + LTRIM$(STR$(_AXIS(i)))
        NEXT
        FOR i = 1 TO _LASTWHEEL(d)
            s = s + "," + LTRIM$(STR$(_WHEEL(i)))
        NEXT
        s = s + " "
        IF c MOD 4 = 0 THEN s = s + CHR$(10)
    LOOP
END SUB
