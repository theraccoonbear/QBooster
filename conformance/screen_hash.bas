' the screen hash of the graphics oracle programs (ADR-1839): screens that differ in a pixel or two, the page shown, the size, the mode or the palette all have hashes of their own
$CONSOLE:ONLY
DIM SHARED qbFr&, qbMax&, qbEvery&, qbNK%, qbWN%, qbWI%, qbKF&(4), qbKV$(4), qbWK$(4)
DIM SHARED seen(2000) AS STRING, n AS LONG, same AS LONG
DIM x AS LONG, y AS LONG, c AS LONG, h AS LONG, i AS LONG

SCREEN 13
one "13 blank"
' one pixel at every place of a word, in two rows and at the end
FOR x = 0 TO 7
    PSET (x, 0), 128: one "pixel" + STR$(x) + " 0": PSET (x, 0), 0
    PSET (x, 1), 128: one "pixel" + STR$(x) + " 1": PSET (x, 1), 0
NEXT
PSET (319, 199), 1: one "last pixel": PSET (319, 199), 0
' two pixels, a word, a row or two apart: the same places of their words
FOR x = 0 TO 3
    PSET (x, 0), 128: PSET (x + 4, 0), 128: one "two in words" + STR$(x): LINE (0, 0)-(319, 3), 0, BF
    PSET (x, 0), 128: PSET (x, 1), 128: one "two in rows" + STR$(x): LINE (0, 0)-(319, 3), 0, BF
    PSET (x, 0), 128: PSET (x, 2), 128: one "two rows apart" + STR$(x): LINE (0, 0)-(319, 3), 0, BF
NEXT
' every two of the first 16 pixels, in the highest and the lowest bit
FOR c = 1 TO 128 STEP 127
    FOR x = 0 TO 14
        FOR y = x + 1 TO 15
            PSET (x, 0), c: PSET (y, 0), c
            IF y <> x + 4 OR c = 1 OR x > 3 THEN one ""
            PSET (x, 0), 0: PSET (y, 0), 0
        NEXT
    NEXT
    say "two of 16 pixels in" + STR$(c) + ":" + STR$(n) + " screens," + STR$(same) + " seen before"
NEXT
' vertical lines of 40 lengths in 5 colours at every place of a word
FOR x = 0 TO 3
    FOR c = 1 TO 5
        FOR h = 0 TO 39
            LINE (x, 10)-(x, 10 + h), c * 48
            one ""
            LINE (x, 10)-(x, 10 + h), 0
        NEXT
    NEXT
    say "lines at" + STR$(x) + ":" + STR$(n) + " screens," + STR$(same) + " seen before"
NEXT
same = 0
again "13 blank again"

' one colour of the palette, in its red, green and blue
FOR i = 1 TO 255 STEP 127
    c = _PALETTECOLOR(i)
    _PALETTECOLOR i, c XOR &H010000: one "red of" + STR$(i)
    _PALETTECOLOR i, c XOR &H000100: one "green of" + STR$(i)
    _PALETTECOLOR i, c XOR &H000001: one "blue of" + STR$(i)
    _PALETTECOLOR i, c
NEXT
again "the palette as it was"

' the page shown, not page 0 and not the page drawn on
SCREEN 7, , 0, 0
one "7 blank"
SCREEN 7, , 1, 0: LINE (0, 0)-(319, 199), 4, BF
again "page 1 drawn, page 0 shown"
SCREEN 7, , 0, 1
one "page 1 shown"
SCREEN 7, , 0, 0
again "page 0 shown again"

' modes and sizes, all of them blank
SCREEN 0: WIDTH 80, 25: CLS: one "text 80 25"
LOCATE 1, 1: PRINT "a";: one "a letter"
CLS: again "text cleared"
COLOR 1: LOCATE 1, 1: PRINT "a";: one "a blue letter": COLOR 7: CLS
c = _PALETTECOLOR(4, 0): _PALETTECOLOR 4, c XOR &H000100, 0: one "a colour of the text's palette": _PALETTECOLOR 4, c, 0
WIDTH 40, 50: CLS: one "text 40 50"
WIDTH 80, 50: CLS: one "text 80 50"
SCREEN 1: one "mode 1"
SCREEN 2: one "mode 2"
SCREEN 8: one "mode 8"
SCREEN 9: one "mode 9"
SCREEN 12: one "mode 12"
SCREEN _NEWIMAGE(200, 320, 256): one "200 320 256"
SCREEN _NEWIMAGE(640, 100, 256): one "640 100 256"
SCREEN _NEWIMAGE(320, 200, 32): one "320 200 32"
SCREEN _NEWIMAGE(200, 320, 32): one "200 320 32"
PSET (199, 319), _RGBA32(0, 0, 0, 1): one "alpha of the last pixel"
' sizes that are no multiple of 4 bytes: 1, 2 and 3 are left over
SCREEN _NEWIMAGE(33, 33, 256): one "33 33 256"
PSET (32, 32), 1: one "its last pixel"
SCREEN _NEWIMAGE(34, 33, 256): one "34 33 256"
PSET (33, 32), 1: one "its last pixel"
PSET (33, 32), 0: PSET (32, 32), 1: one "the one before"
SCREEN _NEWIMAGE(33, 35, 256): one "33 35 256"
PSET (30, 34), 1: one "the first of the three left over"
say STR$(n) + " screens," + STR$(same) + " seen before"
SYSTEM

' SCREEN makes the screen the destination of PRINT
SUB say (what AS STRING)
    DIM d AS LONG
    d = _DEST
    _DEST _CONSOLE
    PRINT what
    _DEST d
END SUB

SUB one (what AS STRING)
    DIM h AS STRING, i AS LONG
    h = QBScreen$
    IF LEN(what) THEN say what + ": " + h
    FOR i = 1 TO n
        IF seen(i) = h THEN same = same + 1: say "the hash of screen" + STR$(i) + " again: " + h: EXIT SUB
    NEXT
    n = n + 1
    seen(n) = h
END SUB

' a screen that was there before must have its hash
SUB again (what AS STRING)
    DIM h AS STRING, i AS LONG
    h = QBScreen$
    FOR i = 1 TO n
        IF seen(i) = h THEN say what + ": the hash of screen" + STR$(i): EXIT SUB
    NEXT
    say what + ": a new hash, " + h
END SUB

'$INCLUDE:'oracle-programs/frames-helper.bas'
