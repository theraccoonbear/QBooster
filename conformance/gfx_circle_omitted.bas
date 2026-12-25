' CIRCLE argument forms on 32-bit images: every combination of colour, start, end and aspect given or left empty, trailing empty slots, literal and variable argument types, the default colour
$CONSOLE:ONLY
DIM SHARED img AS LONG
DIM si AS INTEGER, sl AS LONG, ss AS SINGLE, sd AS DOUBLE, su AS _UNSIGNED LONG, sb AS _BYTE
img = _NEWIMAGE(40, 40, 32)

Wipe img, &HFF000000~&
_DEST img
COLOR &HFF336699~&

Form 0
CIRCLE (20, 20), 12
Form 1
CIRCLE (20, 20), 12, &HFFFFFFFF~&
Form 2
CIRCLE (20, 20), 12, , 1
Form 3
CIRCLE (20, 20), 12, , , 1
Form 4
CIRCLE (20, 20), 12, , , , 0.5
Form 5
CIRCLE (20, 20), 12, &HFFFFFFFF~&, 1
Form 6
CIRCLE (20, 20), 12, &HFFFFFFFF~&, , 1
Form 7
CIRCLE (20, 20), 12, &HFFFFFFFF~&, , , 0.5
Form 8
CIRCLE (20, 20), 12, , 1, 4
Form 9
CIRCLE (20, 20), 12, , -1, , 2
Form 10
CIRCLE (20, 20), 12, , , -4, 2
Form 11
CIRCLE (20, 20), 12, &HFFFFFFFF~&, 1, 4
Form 12
CIRCLE (20, 20), 12, &HFFFFFFFF~&, -1, , 0.5
Form 13
CIRCLE (20, 20), 12, &HFFFFFFFF~&, , -4, 0.5
Form 14
CIRCLE (20, 20), 12, , 1, 4, 3
Form 15
CIRCLE (20, 20), 12, &HFFFFFFFF~&, -1, -4, 0.25
Form 16
CIRCLE (20, 20), 12,
Form 17
CIRCLE (20, 20), 12, ,
Form 18
CIRCLE (20, 20), 12, , ,
Form 19
CIRCLE (20, 20), 12, &HFFFFFFFF~&, -2,
Form 20
CIRCLE STEP(0, 0), 7, , -0.5
Form 21
CIRCLE (20.5, 19.5), 12.5, , 0.7853982, 3.926991, 0.6
Form 22
CIRCLE (20, 20), 12, , 0.785398163397448#, 3.92699081698724#, 0.6#
Form 23
CIRCLE (20, 20), 12, , ATN(1) * 2, ATN(1) * 5, SQR(2) / 3
Form 24
si = 3: sl = 5: ss = 0.3: sd = 2.25: su = &HFF808000~&: sb = -2
CIRCLE (si * 6, sl * 4), si + sl, su, ss, sd, ss + sd
Form 25
CIRCLE (sd * 8, sd * 9), sb, sl - 6, sb, sb + si, si
Form 26
CIRCLE (19.7, 20.2), 11.9, -1, -ss, -sd, sd / si
Form 27
CIRCLE (20, 20), 12, _RGB32(200, 100, 50), 1E-30, 6.28318530717958#, 1E+30
Form 28
CIRCLE (20, 20), 12, &H80FF00FF, 3, 2, -1E+30
Form -1
SYSTEM

SUB Form (n AS INTEGER)
    STATIC last AS INTEGER, started AS INTEGER
    IF started THEN
        _DEST _CONSOLE
        PRINT last; Sum$(&HFF000000~&)
    END IF
    started = -1
    last = n
    Wipe img, &HFF000000~&
    _DEST img
    PSET (20, 20), &HFF00FF00~&
END SUB

SUB Wipe (i AS LONG, bg AS _UNSIGNED LONG)
    _DEST i
    _DONTBLEND
    LINE (0, 0)-(_WIDTH(i) - 1, _HEIGHT(i) - 1), bg, BF
    _BLEND
END SUB

FUNCTION Sum$ (bg AS _UNSIGNED LONG)
    DIM x AS INTEGER, y AS INTEGER, n AS LONG, h AS LONG, c AS _UNSIGNED LONG
    _SOURCE img
    FOR y = 0 TO _HEIGHT(img) - 1
        FOR x = 0 TO _WIDTH(img) - 1
            c = POINT(x, y)
            IF c <> bg THEN
                n = n + 1
                h = (h * 33 + x * 64 + y + _BLUE32(c) * 7 + _GREEN32(c) * 3 + _RED32(c) + _ALPHA32(c)) MOD 1000003
            END IF
        NEXT x
    NEXT y
    Sum$ = STR$(n) + STR$(h)
END FUNCTION
