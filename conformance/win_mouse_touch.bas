' _MOUSEINPUT messages from left-button drags and clicks, the pointer moved only right before a press or while the button is held, as a touch screen gives them: each message's _MOUSEX, _MOUSEY, _MOUSEBUTTON(1) to (3), then the mouse device's events; input injected (docs/adr/1055-*.md), read until the release of Escape; scripts/web-test.sh plays it as touches (docs/adr/1071-*.md)
' window
'> wait ready
'> move 10 5
'> press 1
'> move 20 30
'> move 40 35
'> release 1
'> move 50 10
'> press 1
'> release 1
'> move 5 40
'> press 1
'> move 6 41
'> release 1
'> tap Escape
$CONSOLE
DIM SHARED c AS LONG, s AS STRING, dv AS STRING
DIM k AS LONG, n AS LONG
SCREEN _NEWIMAGE(64, 48, 32)
DO WHILE _MOUSEX = -1 AND n < 500: _DELAY 0.01: n = n + 1: LOOP
' The device's axes scale by the size of the last screen shown (win_mouse_device).
_DELAY 0.5
DO WHILE _MOUSEINPUT: LOOP
DO WHILE _DEVICEINPUT: LOOP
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
PRINT dv
SYSTEM

' Appends every queued mouse message to s, and every mouse device event to dv.
SUB Messages
    DIM d AS LONG
    DO WHILE _MOUSEINPUT
        s = s + LTRIM$(STR$(_MOUSEX)) + "," + LTRIM$(STR$(_MOUSEY)) + ","
        s = s + LTRIM$(STR$(-_MOUSEBUTTON(1))) + LTRIM$(STR$(-_MOUSEBUTTON(2))) + LTRIM$(STR$(-_MOUSEBUTTON(3))) + " "
        c = c + 1
        IF c MOD 6 = 0 THEN s = s + CHR$(10)
    LOOP
    DO
        d = _DEVICEINPUT
        IF d = 2 THEN dv = dv + LTRIM$(STR$(_AXIS(1))) + "," + LTRIM$(STR$(_AXIS(2))) + "," + LTRIM$(STR$(-_BUTTON(1))) + " "
    LOOP WHILE d
END SUB
