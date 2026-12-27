' VARPTR$ of every numeric type, variable-length and fixed-length strings and string array elements: the type byte and the length of 3, the same string for the same variable and a different one for another, use inside a SUB with its arguments and locals
$CONSOLE:ONLY
DIM SHARED img AS LONG, red AS _UNSIGNED LONG, green AS _UNSIGNED LONG, blue AS _UNSIGNED LONG, white AS _UNSIGNED LONG

SUB Dump (title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING, p AS _UNSIGNED LONG, dd AS LONG
    dd = _DEST
    _DEST _CONSOLE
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
    _DEST dd
END SUB

red = _RGB32(255, 0, 0)
green = _RGB32(0, 255, 0)
blue = _RGB32(0, 0, 255)
white = _RGB32(255, 255, 255)
DIM SHARED gl AS LONG, gs AS STRING
DIM i AS INTEGER, l AS LONG, st AS STRING, fx AS STRING * 4
DIM sarr(3) AS STRING, o AS _OFFSET, b AS _BYTE, ub AS _UNSIGNED _BYTE, ui AS _UNSIGNED INTEGER
DIM ul AS _UNSIGNED LONG, q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64, s AS SINGLE, d AS DOUBLE, f AS _FLOAT
DIM uo AS _UNSIGNED _OFFSET
DIM k AS INTEGER
img = _NEWIMAGE(32, 16, 32)
_DEST img
CLS , 0
Show "integer", VARPTR$(i)
Show "long", VARPTR$(l)
Show "single", VARPTR$(s)
Show "double", VARPTR$(d)
Show "int64", VARPTR$(q)
Show "float", VARPTR$(f)
Show "byte", VARPTR$(b)
Show "ubyte", VARPTR$(ub)
Show "uinteger", VARPTR$(ui)
Show "ulong", VARPTR$(ul)
Show "uint64", VARPTR$(uq)
Show "offset", VARPTR$(o)
Show "uoffset", VARPTR$(uo)
Show "string", VARPTR$(st)
Show "fixed", VARPTR$(fx)
Show "element", VARPTR$(sarr(2))
Show "shared long", VARPTR$(gl)
Show "shared string", VARPTR$(gs)
_DEST _CONSOLE
DIM a AS STRING, c AS STRING
a = VARPTR$(l)
c = VARPTR$(i)
PRINT "same variable:"; (VARPTR$(l) = a); (VARPTR$(i) = c)
PRINT "different variables:"; (a = c); (VARPTR$(sarr(1)) = VARPTR$(sarr(2))); (VARPTR$(st) = VARPTR$(gs))
PRINT "same element:"; (VARPTR$(sarr(2)) = VARPTR$(sarr(2)))
k = 2
PRINT "element by variable:"; (VARPTR$(sarr(k)) = VARPTR$(sarr(2)))
PRINT "in an expression:"; LEN(VARPTR$(l) + VARPTR$(i)); ASC(RIGHT$(CHR$(7) + VARPTR$(b), 3)); (LEFT$(VARPTR$(q), 1) = CHR$(5))
l = 4
st = "R2 D2"
_DEST img
WorkArgs l, st
WorkStatic
Dump "static"
_DEST _CONSOLE
PRINT "done"
SYSTEM

SUB Show (n AS STRING, v AS STRING)
    DIM d AS LONG
    d = _DEST
    _DEST _CONSOLE
    PRINT n; ": type"; ASC(v); "length"; LEN(v)
    _DEST d
END SUB

SUB WorkArgs (n AS LONG, t AS STRING)
    DIM lv AS INTEGER, ls AS STRING, nn AS LONG, tt AS STRING
    DIM d AS LONG
    nn = n
    tt = t
    lv = 3
    t = "R2 D2"
    ls = "L1 U1"
    DRAW "BM2,2 R=" + VARPTR$(nn) + " D=" + VARPTR$(lv) + " X" + VARPTR$(tt) + " X" + VARPTR$(ls)
    d = _DEST
    _DEST _CONSOLE
    PRINT "in a SUB:"; ASC(VARPTR$(nn)); ASC(VARPTR$(tt)); ASC(VARPTR$(lv))
    img = d
    Dump "sub"
    _DEST d
END SUB

SUB WorkStatic
    STATIC cnt AS INTEGER
    cnt = cnt + 3
    DRAW "BM12,2 R=" + VARPTR$(cnt)
END SUB
