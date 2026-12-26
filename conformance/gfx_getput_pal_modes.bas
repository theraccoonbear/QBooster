' GET and PUT with coordinates on the 1, 2 and 4 bits per pixel images (_NEWIMAGE 1, 2, 7 to 12): array layouts (packed, planes), widths that leave a partial byte, the stale last byte of a 2-bit row, PSET, PRESET (masked) and XOR round trips, off-image colour masked, PUT width checks
$CONSOLE:ONLY
DEFINT A-Z
DIM a(200) AS INTEGER
ON ERROR GOTO handler
RESTORE modes
FOR n = 1 TO 9
    READ m
    img& = _NEWIMAGE(16, 5, m)
    _DEST img&: _SOURCE img&
    mx = 1
    IF m = 1 OR m = 10 THEN mx = 3
    IF m >= 7 AND m <= 9 OR m = 12 THEN mx = 15
    FOR y = 0 TO 3: FOR x = 0 TO 15: PSET (x, y), (x * 3 + y * 5) MOD (mx + 1): NEXT: NEXT
    FOR i = 0 TO 30: a(i) = 0: NEXT
    GET (1, 0)-(11, 3), a
    _DEST _CONSOLE
    PRINT "mode"; m; ":";
    FOR i = 0 TO 19: PRINT " "; HEX$(a(i));: NEXT: PRINT
    _DEST img&
    LINE (0, 0)-(15, 4), 0, BF
    PUT (2, 1), a, PSET
    _DEST _CONSOLE: show img&: _DEST img&
    LINE (0, 0)-(15, 4), mx, BF
    PUT (0, 0), a, PRESET
    PUT (4, 1), a
    _DEST _CONSOLE: show img&: _DEST img&
    GET (14, 3)-(17, 6), a(100), 99
    _DEST _CONSOLE
    PRINT "off image:";
    FOR i = 100 TO 107: PRINT " "; HEX$(a(i));: NEXT: PRINT
NEXT
PRINT "mode 1 odd width"
img& = _NEWIMAGE(8, 2, 1)
a(0) = 3: a(1) = 1
_DEST img&: PUT (0, 0), a: _DEST _CONSOLE
PRINT "mode 13 width not a multiple of 8"
img& = _NEWIMAGE(8, 2, 13)
a(0) = 4: a(1) = 1
_DEST img&: PUT (0, 0), a: _DEST _CONSOLE
SYSTEM

modes:
DATA 2,1,7,8,9,10,11,12,1

handler:
_DEST _CONSOLE
PRINT "error"; ERR
RESUME NEXT

SUB show (h&)
    s& = _SOURCE
    _SOURCE h&
    FOR y = 0 TO 4
        FOR x = 0 TO 15: PRINT HEX$(POINT(x, y));: NEXT
        PRINT
    NEXT
    _SOURCE s&
END SUB
