' DRAW on SCREEN modes 1, 2, 7 to 13: the graphics cursor starts at the centre of the screen, each mode's aspect, a text screen (error 5), TA and S reset by SCREEN with a mode and by CLS, and kept for each active page
$CONSOLE:ONLY
DIM SHARED saved AS LONG, errn AS INTEGER

SUB Dump (title AS STRING, pg AS LONG)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING, x0 AS INTEGER, y0 AS INTEGER, n AS LONG, sum AS LONG, d AS LONG
    d = _DEST
    _DEST _CONSOLE
    x0 = _WIDTH(pg) \ 2 - 20
    y0 = _HEIGHT(pg) \ 2 - 12
    _SOURCE pg
    FOR y = 0 TO _HEIGHT(pg) - 1
        FOR x = 0 TO _WIDTH(pg) - 1
            IF POINT(x, y) <> 0 THEN n = n + 1: sum = (sum * 31 + x * 7 + y) AND &HFFFFFF
        NEXT x
    NEXT y
    FOR y = y0 TO y0 + 23
        s = ""
        FOR x = x0 TO x0 + 39
            IF POINT(x, y) = 0 THEN s = s + "." ELSE s = s + "#"
        NEXT x
        PRINT title; y - y0; " "; s
    NEXT y
    PRINT title; " pixels"; n; " sum"; sum
    _SOURCE _CONSOLE
    _DEST d
END SUB

DIM modes(8) AS INTEGER, k AS INTEGER, m AS INTEGER
ON ERROR GOTO handler
modes(0) = 1: modes(1) = 2: modes(2) = 7: modes(3) = 8: modes(4) = 9: modes(5) = 10
modes(6) = 11: modes(7) = 12: modes(8) = 13
FOR k = 0 TO 8
    m = modes(k)
    SCREEN m
    DRAW "C1 R6 D6 L6 U6 E5 F5 G5 H5"
    DRAW "BM+10,+0 TA30 R8 U4"
    DRAW "BM-30,-6 S8 A1 R6 D3"
    Dump "scr" + STR$(m), 0
    SCREEN 0
NEXT k
SCREEN 0
errn = 0
DRAW "R3"
_DEST _CONSOLE
PRINT "text screen error"; errn
_DEST 0
SCREEN 13
DRAW "TA45 S8"
DRAW "C14 R10"
SCREEN 13
DRAW "R10"
CLS
DRAW "R10"
SCREEN 7, , 1, 0
DRAW "BM160,100 TA90 S12 C4 R10"
SCREEN 7, , 0, 0
DRAW "BM100,100 C2 R10 D10"
Dump "pages", 0
SCREEN 7, , 1, 0
DRAW "R10"
Dump "pages1", 1
_DEST _CONSOLE
PRINT "done"
SYSTEM

handler:
errn = ERR
RESUME NEXT
