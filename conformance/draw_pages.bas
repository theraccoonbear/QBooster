' DRAW's TA angle and S scale are carried over from the old to the new active page when SCREEN's active page changes (libqb's active page migration), like the graphics cursor: drawing on page 1 after TA and S on page 0 and back
$CONSOLE:ONLY
FUNCTION Cnt& (pg AS LONG)
    DIM x AS INTEGER, y AS INTEGER, n AS LONG, d AS LONG
    d = _SOURCE
    _SOURCE pg
    FOR y = 0 TO _HEIGHT(pg) - 1
        FOR x = 0 TO _WIDTH(pg) - 1
            IF POINT(x, y) <> 0 THEN n = n + 1
        NEXT x
    NEXT y
    _SOURCE d
    Cnt = n
END FUNCTION
SUB Rep (t AS STRING)
    DIM d AS LONG
    d = _DEST
    _DEST _CONSOLE
    PRINT t; " p0="; Cnt(0); " p1="; Cnt(1)
    _DEST d
END SUB
SCREEN 7, , 1, 0
Rep "a"
DRAW "BM160,100 TA90 S12 C4 R10"
Rep "b"
SCREEN 7, , 0, 0
DRAW "BM100,100 C2 R10"
Rep "c"
DRAW "R10"
Rep "d"
SCREEN 7, , 1, 0
DRAW "R10"
Rep "e"
SCREEN 7, , 0, 0
DRAW "TA0 S4"
SCREEN 7, , 1, 0
DRAW "R10"
Rep "f"
SYSTEM
