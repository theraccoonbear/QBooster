' The sdl2 backend's touch controls as a program sees them (docs/adr/1071-*.md, 1072-*.md): the first controller's _DEVICE$ and counts, then every change of its buttons and axes, each axis with its SINGLE's bits, and the left button's presses at the mouse's place; ends when button 8 (Start) is released
$CONSOLE
SCREEN _NEWIMAGE(320, 240, 32)
_DEST _CONSOLE
DIM b(1 TO 32) AS LONG, a(1 TO 16) AS SINGLE
DIM d AS LONG, i AS LONG, v AS LONG, f AS SINGLE, nb AS LONG, na AS LONG, done AS LONG, m AS LONG
DO
    _LIMIT 100
    _DISPLAY
LOOP UNTIL _DEVICES >= 3
nb = _LASTBUTTON(3)
na = _LASTAXIS(3)
PRINT _DEVICE$(3) + STR$(nb) + STR$(na)
DO
    _LIMIT 100
    _DISPLAY
    DO WHILE _MOUSEINPUT
        IF _MOUSEBUTTON(1) <> m THEN
            m = _MOUSEBUTTON(1)
            PRINT "mouse" + STR$(m) + STR$(_MOUSEX \ 10) + STR$(_MOUSEY \ 10)
        END IF
    LOOP
    d = _DEVICEINPUT
    DO WHILE d
        IF d = 3 THEN
            FOR i = 1 TO nb
                v = _BUTTON(i)
                IF v <> b(i) THEN
                    PRINT "button" + STR$(i) + " " + LTRIM$(STR$(v))
                    IF i = 8 AND v = 0 THEN done = -1
                    b(i) = v
                END IF
            NEXT
            FOR i = 1 TO na
                f = _AXIS(i)
                IF f <> a(i) THEN
                    PRINT "axis" + STR$(i) + " " + LTRIM$(STR$(f)) + " " + HEX$(CVL(MKS$(f)))
                    a(i) = f
                END IF
            NEXT
        END IF
        d = _DEVICEINPUT
    LOOP
LOOP UNTIL done
SYSTEM
