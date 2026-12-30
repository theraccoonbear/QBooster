' browser: _MESSAGEBOX, a box in the page (docs/adr/1692-*.md; scripts/web-test-box.mjs). The check writes /tmp/ask: type, icon, default button, how many boxes in a row, title and text, with CHR$(1) between them; type "statement" is the statement. Prints each answer, and every key, mouse button, wheel step, controller button, d-pad (left, right) and triggers (left 1, right 2) that the program gets
$CONSOLE
DIM k AS LONG, d AS LONG, button AS LONG, wasbutton AS LONG, pad AS LONG, waspad AS LONG, wheel AS LONG, hat AS LONG, washat AS LONG, trigger AS LONG, wastrigger AS LONG
SCREEN _NEWIMAGE(320, 200, 32)
CLS , _RGB32(0, 0, 170)
_DEST _CONSOLE
PRINT "ready"
DO
    _LIMIT 100
    IF _FILEEXISTS("/tmp/ask") THEN ask
    DO
        k = _KEYHIT
        IF k THEN PRINT "key"; k
    LOOP WHILE k
    DO WHILE _MOUSEINPUT
        button = _MOUSEBUTTON(1)
        IF button <> wasbutton THEN PRINT "mouse"; button
        wasbutton = button
        wheel = _MOUSEWHEEL
        IF wheel THEN PRINT "wheel"; wheel
    LOOP
    DO
        d = _DEVICEINPUT
        IF d > 2 THEN pad = _BUTTON(1): hat = _AXIS(7): trigger = -(_AXIS(3) > 0) - 2 * (_AXIS(6) > 0)
        IF pad <> waspad THEN PRINT "pad"; pad
        waspad = pad
        IF hat <> washat THEN PRINT "hat"; hat
        washat = hat
        IF trigger <> wastrigger THEN PRINT "trigger"; trigger
        wastrigger = trigger
    LOOP WHILE d
LOOP UNTIL _FILEEXISTS("/tmp/end")
SYSTEM

SUB ask
    DIM a AS STRING, part(1 TO 5) AS STRING, i AS LONG, n AS LONG, at AS LONG
    OPEN "/tmp/ask" FOR BINARY AS #1
    a = SPACE$(LOF(1))
    GET #1, , a
    CLOSE #1
    KILL "/tmp/ask"
    FOR i = 1 TO 5
        at = INSTR(a, CHR$(1))
        part(i) = LEFT$(a, at - 1)
        a = MID$(a, at + 1)
    NEXT
    IF part(4) = "tone" THEN SOUND 440, 36.4: part(4) = "1"
    FOR i = 1 TO VAL(part(4))
        IF part(1) = "statement" THEN
            _MESSAGEBOX part(5), a, part(2)
            PRINT "shown"
        ELSE
            n = _MESSAGEBOX(part(5), a, part(1), part(2), VAL(part(3)))
            PRINT "answer"; n
        END IF
    NEXT
    PRINT "down"; _KEYDOWN(97); _KEYDOWN(100304)
END SUB
