' libretro core probe (scripts/libretro-test.sh): a plain first frame (so no
' automatic display), then 90 frames drawn from the frame number alone, a
' SCREEN size change at frame 45, 800 audio frames a frame, and every key,
' mouse and controller event logged to the console.
$CONSOLE
OPTION _EXPLICIT
DIM f AS LONG, i AS LONG, k AS LONG, d AS LONG, n AS LONG, scr AS LONG
DIM v AS SINGLE, a$
scr = _NEWIMAGE(320, 240, 32)
SCREEN scr
LINE (0, 0)-(319, 239), _RGB32(1, 2, 3), BF
_DISPLAY
FOR f = 0 TO 89
    IF f = 45 THEN
        scr = _NEWIMAGE(400, 300, 32)
        SCREEN scr
    END IF
    LINE (0, 0)-(_WIDTH - 1, _HEIGHT - 1), _RGB32(f * 2, 40, 255 - f * 2), BF
    LINE (f, 10)-(f + 20, 30), _RGB32(255, 255, 0), BF
    _PRINTSTRING (8, 100), "frame" + STR$(f)
    FOR i = 0 TO 799
        v = ((f * 800 + i) MOD 200 - 100) / 100
        _SNDRAW v, -v / 2
    NEXT
    _SNDRAWDONE
    _DEST _CONSOLE
    DO
        k = _KEYHIT
        IF k = 0 THEN EXIT DO
        PRINT "key" + STR$(k)
    LOOP
    DO
        d = _DEVICEINPUT
        IF d = 0 THEN EXIT DO
        IF d > 2 THEN
            PRINT "device" + STR$(d) + " " + _DEVICE$(d)
            FOR n = 1 TO _LASTBUTTON(d)
                IF _BUTTONCHANGE(n) THEN PRINT "  button" + STR$(n) + STR$(_BUTTON(n))
            NEXT
            a$ = "  axes"
            FOR n = 1 TO _LASTAXIS(d)
                a$ = a$ + STR$(_AXIS(n))
            NEXT
            PRINT a$
        END IF
    LOOP
    DO WHILE _MOUSEINPUT
        PRINT "mouse" + STR$(_MOUSEX) + STR$(_MOUSEY) + STR$(_MOUSEBUTTON(1)) + STR$(_MOUSEBUTTON(2)) + STR$(_MOUSEWHEEL)
    LOOP
    _DEST scr
    _DISPLAY
NEXT
_DEST _CONSOLE
PRINT "done"
SYSTEM
