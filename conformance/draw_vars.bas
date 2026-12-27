' DRAW numeric arguments given as =variable with VARPTR$: every numeric type, negative and zero values, on movements, M, A, TA, S, C and P; bad forms (no VARPTR$ string, a sign or digits before the =, a string variable, a short or unknown string)
$CONSOLE:ONLY
DIM SHARED img AS LONG, saved AS LONG, red AS _UNSIGNED LONG, green AS _UNSIGNED LONG, blue AS _UNSIGNED LONG, white AS _UNSIGNED LONG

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
DIM b AS _BYTE, ub AS _UNSIGNED _BYTE, i AS INTEGER, ui AS _UNSIGNED INTEGER, l AS LONG, ul AS _UNSIGNED LONG
DIM q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64, s AS SINGLE, d AS DOUBLE, f AS _FLOAT, o AS _OFFSET, uo AS _UNSIGNED _OFFSET
DIM n AS INTEGER, ang AS SINGLE, sc AS INTEGER, col AS _UNSIGNED LONG, x AS INTEGER, y AS INTEGER
DIM arrs(3) AS STRING
ON ERROR GOTO handler
b = 3: ub = 200: i = -4: ui = 7: l = 5: ul = 3: q = 4: uq = 2: s = 2.5: d = 3.75: f = 1: o = 6: uo = 2

Setup
DRAW "BM2,2 R=" + VARPTR$(b) + " D=" + VARPTR$(b)
Setup
DRAW "BM2,2 R=" + VARPTR$(ub) + " BR2 R=" + VARPTR$(ui)
Setup
DRAW "BM30,2 L=" + VARPTR$(i) + " D=" + VARPTR$(l) + " R=" + VARPTR$(ul)
Setup
DRAW "BM2,2 R=" + VARPTR$(q) + " D=" + VARPTR$(uq) + " R=" + VARPTR$(s) + " D=" + VARPTR$(d)
Setup
DRAW "BM2,2 R=" + VARPTR$(f) + " D=" + VARPTR$(o) + " R=" + VARPTR$(uo)
Setup
x = 20: y = 10
DRAW "BM=" + VARPTR$(x) + ",=" + VARPTR$(y) + " M+=" + VARPTR$(l) + ",+=" + VARPTR$(l)
Setup
x = 6: y = 3
DRAW "BM2,2 M=" + VARPTR$(x) + ", " + "=" + VARPTR$(y)
DRAW "BM=" + VARPTR$(x) + ",=" + VARPTR$(y) + " M=" + VARPTR$(l) + ",=" + VARPTR$(i)
Setup
ang = 45: sc = 8: col = red: n = 3
DRAW "BM4,4 TA=" + VARPTR$(ang) + " S=" + VARPTR$(sc) + " C=" + VARPTR$(col) + " R=" + VARPTR$(n) + " F=" + VARPTR$(n)
Setup
n = 2
DRAW "BM10,2 A=" + VARPTR$(n) + " R5 A=" + VARPTR$(n) + " R5"
Setup
n = 0
DRAW "BM2,2 R=" + VARPTR$(n) + " D=" + VARPTR$(n) + " U=" + VARPTR$(n)
Setup
n = -3
DRAW "BM10,6 R=" + VARPTR$(n) + " D=" + VARPTR$(n) + " L=" + VARPTR$(n) + " U=" + VARPTR$(n)
Setup
x = 4: y = 4
DRAW "BM2,2 P" + STR$(red) + ",=" + VARPTR$(col)
col = white
DRAW "BM2,2 P=" + VARPTR$(x) + ",=" + VARPTR$(col)
Setup
n = 3
Form 1
DRAW "BM2,2 R=" + VARPTR$(n) + "=" + VARPTR$(n)
Form 2
DRAW "BM2,2 R =" + VARPTR$(n) + " D = " + VARPTR$(n)
Form 3
DRAW "BM2,2 R" + VARPTR$(n)
Form 4
DRAW "BM2,2 R=" + LEFT$(VARPTR$(n), 2)
Form 5
DRAW "BM2,2 R="
Form 6
DRAW "BM2,2 R=" + VARPTR$(n) + " R="
Form 7
DRAW "BM2,2 R5=" + VARPTR$(n)
Form 8
DRAW "BM2,2 R-=" + VARPTR$(n)
Form 9
DRAW "BM2,2 R.=" + VARPTR$(n)
Form 10
DRAW "BM2,2 R+=" + VARPTR$(n)
Form 11
DRAW "BM2,2 R=" + VARPTR$(arrs(1))
Form 12
DRAW "BM2,2 R=" + CHR$(99) + CHR$(1) + CHR$(0)
Form 13
DRAW "BM2,2 R=" + CHR$(3) + CHR$(0) + CHR$(0)
Form 14
DRAW "BM2,2 R=" + CHR$(0) + CHR$(0) + CHR$(0)
_DEST _CONSOLE
Dump "bad"
PRINT "done"
SYSTEM

handler:
saved = _DEST
_DEST _CONSOLE
PRINT "error"; ERR
_DEST saved
RESUME NEXT

SUB Setup
    IF img <> 0 THEN
        _DEST _CONSOLE
        Dump "v"
    END IF
    img = _NEWIMAGE(32, 16, 32)
    _DEST img
    CLS , 0
END SUB

SUB Form (k AS INTEGER)
    DIM saved AS LONG
    saved = _DEST
    _DEST _CONSOLE
    PRINT "form"; k
    _DEST saved
END SUB
