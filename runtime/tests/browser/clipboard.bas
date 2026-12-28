' browser: _CLIPBOARD$ and the system clipboard (docs/adr/1709-*.md). A key at a time: 1, 2 and 3 set a text (2: UTF-8 with line ends, 3: not UTF-8), Ctrl+V and Shift+Insert paste, r reads with no paste, i reads after an image, q ends; prints what each read, which scripts/web-test.mjs --check clipboard compares with what it put on the clipboard
$CONSOLE
DIM k AS STRING
SCREEN _NEWIMAGE(64, 48, 32)
_DISPLAY
_DEST _CONSOLE
PRINT "start"; LEN(_CLIPBOARD$); _CLIPBOARDIMAGE
DO
    _LIMIT 100
    k = INKEY$
    SELECT CASE k
        CASE "": ' no key
        CASE "1": _CLIPBOARD$ = "copied": PRINT "set 1"
        CASE "2": _CLIPBOARD$ = "na" + CHR$(195) + CHR$(175) + "ve " + CHR$(240) + CHR$(159) + CHR$(152) + CHR$(128) + CHR$(13) + CHR$(10) + "two": PRINT "set 2"
        CASE "3": _CLIPBOARD$ = "bytes " + CHR$(255) + CHR$(129): PRINT "set 3"
        CASE CHR$(22): show "ctrl+v"
        CASE CHR$(0) + "R": show "shift+insert"
        CASE "r": show "read"
        CASE "i": _CLIPBOARDIMAGE = 0: PRINT "image "; _CLIPBOARDIMAGE < -1: show "after image"
        CASE ELSE: PRINT "key"; ASC(k)
    END SELECT
LOOP UNTIL k = "q"
SYSTEM

SUB show (what AS STRING)
    DIM t AS STRING, i AS LONG
    t = _CLIPBOARD$
    PRINT what; ":"; LEN(t);
    FOR i = 1 TO LEN(t)
        IF i <= 40 THEN PRINT " "; HEX$(ASC(t, i));
    NEXT
    PRINT
END SUB
