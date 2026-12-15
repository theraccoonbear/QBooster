' STEP forms of PSET, LINE, _PUTIMAGE (both rectangles) and _PRINTSTRING, _SMOOTH, and COLOR with the foreground skipped
$CONSOLE:ONLY
DIM src AS LONG, dst AS LONG, txt AS LONG, x AS LONG, y AS LONG, s AS STRING, nf AS LONG, nb AS LONG, nz AS LONG
src = _NEWIMAGE(2, 2, 32): dst = _NEWIMAGE(10, 6, 32): txt = _NEWIMAGE(24, 16, 32)
_DEST src
PSET (0, 0), _RGB32(255, 0, 0): PSET (1, 0), _RGB32(0, 255, 0): PSET (0, 1), _RGB32(0, 0, 255): PSET (1, 1), _RGB32(255, 255, 255)
_DEST dst
_DONTBLEND
LINE (0, 0)-(9, 5), _RGB32(0, 0, 0), BF
PSET (1, 1)
_PUTIMAGE STEP(1, 0)-STEP(1, 1), src, dst
PSET (5, 1)
_PUTIMAGE STEP(0, 0), src, dst
_PUTIMAGE (7, 0)-(8, 1), src, dst, STEP(1, 0)-STEP(0, 1)
_PUTIMAGE (0, 3)-(3, 5), src, dst, , _SMOOTH
_PUTIMAGE (4, 4), src, dst, (0, 0)-(1, 0), _SMOOTH
PSET (5, 3)
PSET STEP(1, 1), _RGB32(1, 2, 3)
LINE STEP(-1, -1)-STEP(-1, 0), _RGB32(9, 8, 7)
_DEST txt
COLOR , _RGB32(0, 0, 200)
COLOR _RGB32(250, 250, 250)
_PRINTSTRING (0, 0), "A"
_PRINTSTRING STEP(0, 0), "B"
_DEST _CONSOLE
_SOURCE dst
FOR y = 0 TO 5
    s = ""
    FOR x = 0 TO 9
        s = s + HEX$(POINT(x, y)) + " "
    NEXT x
    PRINT s
NEXT y
_SOURCE txt
FOR y = 0 TO 15
    FOR x = 0 TO 23
        IF POINT(x, y) = _RGB32(250, 250, 250) THEN
            nf = nf + 1
        ELSEIF POINT(x, y) = _RGB32(0, 0, 200) THEN
            nb = nb + 1
        ELSE
            nz = nz + 1
        END IF
    NEXT x
NEXT y
PRINT "text pixels: foreground"; nf; "background"; nb; "other"; nz
SYSTEM
