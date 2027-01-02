' $RESIZE:ON in the page (scripts/web-test-resize.mjs, docs/adr/1701-*.md). The title says how many sizes of the window
' came that are not the screen's own, the last of them, and the press that came last. By key: t, the screen takes that
' size; o, always another one; i, it stays as it is; f and w, full screen and back; n and y, _RESIZE OFF and ON; 1 to 4,
' a screen of that size, for the time of a frame
$RESIZE:ON
DIM how AS STRING, k AS STRING, n AS LONG, w AS LONG, h AS LONG, x AS LONG, y AS LONG, i AS LONG
SCREEN _NEWIMAGE(640, 400, 32)
how = "o"
DO
    _LIMIT 60
    k = INKEY$
    SELECT CASE k
        CASE "t", "o", "i": how = k
        CASE "f": _FULLSCREEN
        CASE "w": _FULLSCREEN _OFF
        CASE "n": _RESIZE OFF
        CASE "y": _RESIZE ON
        CASE "1": SCREEN _NEWIMAGE(960, 640, 32)
        CASE "2": SCREEN _NEWIMAGE(1920, 1080, 32)
        CASE "3": SCREEN _NEWIMAGE(2560, 1600, 32)
        CASE "4": SCREEN _NEWIMAGE(3840, 2160, 32)
    END SELECT
    IF _RESIZE THEN
        IF _RESIZEWIDTH <> _WIDTH OR _RESIZEHEIGHT <> _HEIGHT THEN
            n = n + 1: w = _RESIZEWIDTH: h = _RESIZEHEIGHT
            IF how = "t" THEN SCREEN _NEWIMAGE(w, h, 32)
            ' smaller and larger than the window in turn
            IF how = "o" THEN SCREEN _NEWIMAGE(w + 37 - 74 * (n AND 1), h + 23 - 46 * (n AND 1), 32)
        END IF
    END IF
    DO WHILE _MOUSEINPUT
        IF _MOUSEBUTTON(1) THEN x = _MOUSEX: y = _MOUSEY
    LOOP
    CLS
    ' a picture that changes, with an edge that is seen
    LINE (0, 0)-(_WIDTH - 1, _HEIGHT - 1), _RGB32(255, 255, 0), B
    i = (i + 1) MOD 200: LINE (i, 20)-(i + 9, 29), _RGB32(0, 255, 0), BF
    _TITLE STR$(n) + STR$(w) + STR$(h) + STR$(x) + STR$(y)
    _DISPLAY
LOOP UNTIL k = CHR$(27)
SYSTEM
