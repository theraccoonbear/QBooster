' DRAW X (execute a string through VARPTR$): variable-length and fixed-length strings, an array element, nesting, an empty string, the string read when DRAW runs, drawing state shared with the caller, bad forms (no string, a short, numeric or non-VARPTR$ string, a string that calls itself)
$CONSOLE:ONLY
DIM SHARED img AS LONG, red AS _UNSIGNED LONG, green AS _UNSIGNED LONG, blue AS _UNSIGNED LONG, white AS _UNSIGNED LONG

SUB Dump (title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING, p AS _UNSIGNED LONG
    _SOURCE img
    FOR y = 0 TO _HEIGHT(img) - 1
        s = ""
        FOR x = 0 TO _WIDTH(img) - 1
            p = POINT(x, y)
            IF p = 0 THEN
                s = s + "."
            ELSEIF p = white THEN
                s = s + "#"
            ELSEIF p = red THEN
                s = s + "r"
            ELSEIF p = green THEN
                s = s + "g"
            ELSEIF p = blue THEN
                s = s + "b"
            ELSE
                s = s + "?"
            END IF
        NEXT x
        PRINT title; y; " "; s
    NEXT y
    _SOURCE _CONSOLE
END SUB

red = _RGB32(255, 0, 0)
green = _RGB32(0, 255, 0)
blue = _RGB32(0, 0, 255)
white = _RGB32(255, 255, 255)
DIM SHARED saved AS LONG
DIM cs AS STRING, lp AS STRING, ch AS STRING, sq AS STRING, tri AS STRING, outer AS STRING, md AS STRING, inner AS STRING, fx AS STRING * 6, e AS STRING
DIM arrs(3) AS STRING
DIM k AS INTEGER
ON ERROR GOTO handler
sq = "R4 D4 L4 U4"
tri = "E3 F3 L6"
inner = "R2"
md = "X" + VARPTR$(inner) + " D2 X" + VARPTR$(inner)
outer = "X" + VARPTR$(md) + " BD3 X" + VARPTR$(inner)
fx = "R3 D3"
arrs(2) = "R2 U2 R2"
e = ""

Fresh
Form 1
DRAW "BM2,2 X" + VARPTR$(sq)
DRAW "BM12,2 x" + VARPTR$(tri) + " BM20,2 X" + VARPTR$(sq) + ";X" + VARPTR$(tri)
Form 2
DRAW "BM2,12 X" + VARPTR$(outer)
Form 3
DRAW "BM20,12 X" + VARPTR$(fx) + " X" + VARPTR$(arrs(2)) + " X" + VARPTR$(e) + " U1"
Form 4
ch = "R1"
DRAW "BM30,12 X" + VARPTR$(ch) + " X" + VARPTR$(ch)
ch = "D1 D1 D1"
DRAW "X" + VARPTR$(ch)
PSET STEP(0, 0), red
Form 5
DRAW "BM2,20 TA45 X" + VARPTR$(inner) + " C" + STR$(green) + " X" + VARPTR$(inner)
ch = "C" + STR$(blue) + " S8 R2 D1 U1 L1"
DRAW "X" + VARPTR$(ch) + " R2"
Form 6
DRAW "BM2,22 X" + VARPTR$(inner)
DRAW "X" + VARPTR$(e)
DRAW "X" + VARPTR$(arrs(1))
Form 7
cs = "R5 X"
DRAW "BM2,23 X" + VARPTR$(cs) + " U1"
Form 8
DRAW "BM2,23 X"
Form 9
DRAW "BM2,23 X" + CHR$(3)
Form 10
DRAW "BM2,23 X" + CHR$(3) + CHR$(1)
Form 11
DRAW "BM2,23 X" + CHR$(2) + CHR$(0) + CHR$(0)
Form 12
k = 1
DRAW "BM2,23 X" + VARPTR$(k)
Form 13
DRAW "BM2,23 X" + LEFT$(VARPTR$(inner), 2)
Form 14
DRAW "BM2,23 X " + VARPTR$(inner)
Form 15
DRAW "BM2,23 XX" + VARPTR$(inner)
Form 16
lp = "X" + VARPTR$(lp)
DRAW "BM2,23 R1 X" + VARPTR$(lp)
_DEST _CONSOLE
Dump "x"
PRINT "done"
SYSTEM

handler:
saved = _DEST
_DEST _CONSOLE
PRINT "error"; ERR
_DEST saved
RESUME NEXT

SUB Fresh
    img = _NEWIMAGE(40, 24, 32)
    _DEST img
    CLS , 0
END SUB

SUB Form (n AS INTEGER)
    DIM s AS LONG
    s = _DEST
    _DEST _CONSOLE
    PRINT "form"; n
    _DEST s
END SUB
