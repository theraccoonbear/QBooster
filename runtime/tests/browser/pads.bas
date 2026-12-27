' The controllers the page reports, as a program sees them (docs/adr/1498-*.md): a line for each change of a controller's name, button count and axis count, and for each change of its buttons and axes after an event: "pad N B=pressed buttons A=axis:thousandths of the axes not 0"; scripts/web-test.mjs --check pads feeds the page synthetic gamepads and compares the lines
$CONSOLE:ONLY
DIM nm(3 TO 8) AS STRING, st(3 TO 8) AS STRING
DIM d AS LONG, n AS LONG, i AS LONG, s AS STRING, t AS STRING, v AS LONG
DO
    _LIMIT 100
    FOR n = 3 TO _DEVICES
        IF n <= 8 THEN
            t = _DEVICE$(n) + STR$(_LASTBUTTON(n)) + STR$(_LASTAXIS(n))
            IF t <> nm(n) THEN
                nm(n) = t
                PRINT "dev" + STR$(n) + " " + t
            END IF
        END IF
    NEXT
    d = _DEVICEINPUT
    DO WHILE d
        IF d >= 3 AND d <= 8 THEN
            s = " B="
            FOR i = 1 TO _LASTBUTTON(d)
                IF _BUTTON(i) THEN s = s + LTRIM$(STR$(i)) + ","
            NEXT
            s = s + " A="
            FOR i = 1 TO _LASTAXIS(d)
                v = _ROUND(_AXIS(i) * 1000)
                IF v <> 0 THEN s = s + LTRIM$(STR$(i)) + ":" + LTRIM$(STR$(v)) + ","
            NEXT
            IF s <> st(d) THEN
                st(d) = s
                PRINT "pad" + STR$(d) + s
            END IF
        END IF
        d = _DEVICEINPUT
    LOOP
LOOP
