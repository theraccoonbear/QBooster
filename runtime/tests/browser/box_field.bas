' browser: _INPUTBOX$ and _COLORCHOOSERDIALOG, boxes with a field in the page (docs/adr/1904-*.md; scripts/web-test-field.mjs). The check writes /tmp/ask: form, title, text and initial text or colour, with CHR$(1) between them. An answer of _INPUTBOX$ goes to /tmp/answer, for a password may not be printed; its length and that of the clipboard are printed, a colour as HEX$. Prints also every key and controller button that the program gets
$CONSOLE
DIM k AS LONG, d AS LONG, pad AS LONG, waspad AS LONG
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
    DO
        d = _DEVICEINPUT
        IF d > 2 THEN pad = _BUTTON(1)
        IF pad <> waspad THEN PRINT "pad"; pad
        waspad = pad
    LOOP WHILE d
LOOP
SYSTEM

SUB ask
    DIM a AS STRING, part(1 TO 3) AS STRING, i AS LONG, at AS LONG
    OPEN "/tmp/ask" FOR BINARY AS #1
    a = SPACE$(LOF(1))
    GET #1, , a
    CLOSE #1
    KILL "/tmp/ask"
    FOR i = 1 TO 3
        at = INSTR(a, CHR$(1))
        part(i) = LEFT$(a, at - 1)
        a = MID$(a, at + 1)
    NEXT
    SELECT CASE part(1)
        CASE "colour": PRINT "colour "; HEX$(_COLORCHOOSERDIALOG(part(2), VAL(a))): EXIT SUB
        CASE "colour alone": PRINT "colour "; HEX$(_COLORCHOOSERDIALOG(part(2))): EXIT SUB
        CASE "initial": a = _INPUTBOX$(part(2), part(3), a)
        CASE "alone": a = _INPUTBOX$(part(2), part(3))
        CASE "bare": a = _INPUTBOX$
    END SELECT
    IF _FILEEXISTS("/tmp/answer") THEN KILL "/tmp/answer"
    OPEN "/tmp/answer" FOR BINARY AS #1
    PUT #1, , a
    CLOSE #1
    PRINT "text"; LEN(a); LEN(_CLIPBOARD$)
END SUB
