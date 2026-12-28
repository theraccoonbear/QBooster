' Every key the program gets, for the phone's keyboard (docs/adr/1779-*.md; scripts/web-test-keyboard.mjs): INKEY$'s bytes, a sum of what _KEYDOWN shows (1 Shift, 2 Ctrl, 4 Alt, 8 the letter j), the mouse button at each message and, as state, when all are read; Home, End, F11 and F12 move, show and hide the cursor, @ moves it 1.5 seconds later, F10 ends
$CONSOLE
DIM k AS STRING, held AS LONG, was AS LONG, button AS LONG, wasbutton AS LONG, wasstate AS LONG, moves AS DOUBLE
WIDTH 80, 25
LOCATE 1, 1, 1
say "ready"
DO
    _LIMIT 100
    IF moves > 0 AND TIMER(.001) >= moves THEN LOCATE 12, 30: moves = 0
    held = 0
    IF _KEYDOWN(100303) OR _KEYDOWN(100304) THEN held = 1
    IF _KEYDOWN(100305) OR _KEYDOWN(100306) THEN held = held + 2
    IF _KEYDOWN(100307) OR _KEYDOWN(100308) THEN held = held + 4
    IF _KEYDOWN(106) THEN held = held + 8
    IF held <> was THEN say "held" + STR$(held)
    was = held
    DO
        k = INKEY$
        IF LEN(k) = 0 THEN EXIT DO
        IF LEN(k) = 1 THEN say "key" + STR$(ASC(k)) ELSE say "key 0" + STR$(ASC(k, 2))
        SELECT CASE k
            CASE CHR$(0) + "G": LOCATE 1, 1
            CASE CHR$(0) + "O": LOCATE 24, 70
            CASE CHR$(0) + CHR$(133): LOCATE , , 1
            CASE CHR$(0) + CHR$(134): LOCATE , , 0
            CASE CHR$(0) + "D": SYSTEM
            CASE "@": moves = TIMER(.001) + 1.5
            CASE " " TO "~": PRINT k;
        END SELECT
    LOOP
    DO WHILE _MOUSEINPUT
        button = _MOUSEBUTTON(1)
        IF button <> wasbutton THEN say "mouse " + LTRIM$(STR$(button)) + STR$(_MOUSEX) + STR$(_MOUSEY)
        wasbutton = button
    LOOP
    button = _MOUSEBUTTON(1)
    IF button <> wasstate THEN say "state " + LTRIM$(STR$(button))
    wasstate = button
LOOP

SUB say (text AS STRING)
    _DEST _CONSOLE
    PRINT text
    _DEST 0
END SUB
