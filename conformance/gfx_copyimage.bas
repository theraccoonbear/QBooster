' _COPYIMAGE: pixels, size, blend state, font, print mode, colours and cursor of the copy; independence; handle numbering; the mode argument; text pages; invalid handles
$CONSOLE:ONLY
DIM SHARED a AS LONG, b AS LONG, c AS LONG, d AS LONG, e AS LONG, t AS LONG, i AS INTEGER

SUB Dump (img AS LONG, title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING, sum AS _UNSIGNED LONG
    _SOURCE img
    sum = 0
    FOR y = 0 TO _HEIGHT(img) - 1
        s = ""
        FOR x = 0 TO _WIDTH(img) - 1
            s = s + " " + HEX$(POINT(x, y))
            sum = (sum * 31 + POINT(x, y)) AND &HFFFFFF
        NEXT x
        PRINT title; y; s
    NEXT y
    PRINT title; " sum"; sum
    _SOURCE _CONSOLE
END SUB

SUB State (img AS LONG, title AS STRING)
    PRINT title; img; _WIDTH(img); _HEIGHT(img); _BLEND(img); _FONT(img); _PRINTMODE(img)
END SUB

ON ERROR GOTO handler

a = _NEWIMAGE(5, 3, 32)
_DEST a
FOR i = 0 TO 14
    PSET (i MOD 5, i \ 5), _RGBA32(i * 17, 255 - i * 9, i * 3, 40 + i * 15)
NEXT i
PSET (2, 1), &H80FF8000~&
_DONTBLEND
_FONT 8
_PRINTMODE _KEEPBACKGROUND
COLOR &HFFFFFF00~&, &HFF0000FF~&
PSET (4, 2)
_DEST _CONSOLE

b = _COPYIMAGE(a)
State a, "original"
State b, "copy"
Dump a, "a"
Dump b, "b"

PRINT "copy changed, original kept"
_DEST b
PSET (0, 0), &HFF010203
LINE (1, 1)-(3, 2), &H11223344, BF
_DEST _CONSOLE
Dump a, "a"
Dump b, "b"
PRINT "original changed, copy kept"
_DEST a
PSET (4, 0), &HFFABCDEF
_DEST _CONSOLE
Dump a, "a"
Dump b, "b"

PRINT "copy state is separate"
_BLEND b
_FONT 14, b
_PRINTMODE _ONLYBACKGROUND, b
State a, "original"
State b, "copy"

PRINT "the copy keeps the graphics cursor and colours"
c = _NEWIMAGE(24, 10, 32)
_DEST c
LINE (0, 0)-(23, 9), &HFF336699, BF
COLOR &HFFFFFF00~&, &HFF0000FF~&
_FONT 8
_PRINTMODE _KEEPBACKGROUND
PSET (3, 2)
_DEST _CONSOLE
d = _COPYIMAGE(c)
_DEST d
PSET STEP(2, 1)
_PRINTSTRING (8, 1), "x"
_DEST _CONSOLE
Dump d, "d"
_DEST c
PSET STEP(2, 1)
_DEST _CONSOLE
_SOURCE c
PRINT "original cursor pixel"; HEX$(POINT(5, 3))
_SOURCE _CONSOLE

PRINT "a copy of a copy"
e = _COPYIMAGE(d)
State e, "copy of copy"
_SOURCE e
PRINT HEX$(POINT(5, 3)); " "; HEX$(POINT(9, 3))
_SOURCE _CONSOLE

PRINT "handle numbering"
PRINT a; b; c; d; e
_FREEIMAGE b
_FREEIMAGE d
t = _COPYIMAGE(a)
PRINT "reuse"; t
State t, "reused"
b = _COPYIMAGE(a)
PRINT "reuse"; b
d = _COPYIMAGE(e)
PRINT "next"; d
_FREEIMAGE t
t = _NEWIMAGE(2, 2, 32)
PRINT "newimage after freeing a copy"; t

PRINT "mode argument"
t = _COPYIMAGE(a, 32)
State t, "mode 32"
_FREEIMAGE t
t = 77
t = _COPYIMAGE(a, 256)
PRINT "mode 256"; t
t = 77
t = _COPYIMAGE(a, 0)
PRINT "mode 0"; t
t = 77
t = _COPYIMAGE(a, 13)
PRINT "mode 13"; t

PRINT "invalid handles"
t = 77
t = _COPYIMAGE(-999)
PRINT "-999"; t
_FREEIMAGE e
t = 77
t = _COPYIMAGE(e)
PRINT "freed"; t
t = 77
t = _COPYIMAGE(-1)
PRINT "-1"; t

PRINT "text pages"
t = _COPYIMAGE(0)
State t, "page 0"
_FREEIMAGE t
PRINT "freed copy of page 0"
t = _COPYIMAGE(0, 0)
State t, "page 0 mode 0"
_FREEIMAGE t
t = 77
t = _COPYIMAGE(0, 32)
PRINT "page 0 mode 32"; t
t = _COPYIMAGE(_CONSOLE)
State t, "console"
_FREEIMAGE t
t = _COPYIMAGE(3)
State t, "page 3"
PRINT "done"
SYSTEM

handler:
PRINT "error"; ERR
RESUME NEXT
