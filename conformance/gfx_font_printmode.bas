' _FONT and _PRINTMODE as functions with and without an image argument, on fresh and changed images and text pages; _FONT n restoring a saved value; font and mode numbers that fail
$CONSOLE:ONLY
DIM SHARED a AS LONG, b AS LONG, n AS LONG, t AS LONG, f AS LONG, m AS INTEGER, k AS INTEGER

SUB Show (title AS STRING, img AS LONG)
    PRINT title; _FONT(img); _PRINTMODE(img)
END SUB

ON ERROR GOTO handler

a = _NEWIMAGE(16, 16, 32)
b = _NEWIMAGE(8, 8, 32)
Show "fresh", a
PRINT "console"; _FONT; _PRINTMODE; _FONT(_CONSOLE); _PRINTMODE(_CONSOLE)
PRINT "page 0"; _FONT(0); _PRINTMODE(0); "page 9"; _FONT(9); _PRINTMODE(9)

_PRINTMODE _KEEPBACKGROUND, a
Show "keep", a
_PRINTMODE _ONLYBACKGROUND, a
Show "only", a
_PRINTMODE _FILLBACKGROUND, a
Show "fill", a

_FONT 8, a
Show "font 8", a
_FONT 14, a
Show "font 14", a
_FONT 16, a
Show "font 16", a
Show "other image unchanged", b

PRINT "on the destination"
_DEST a
_FONT 8
_PRINTMODE _ONLYBACKGROUND
f = _FONT: m = _PRINTMODE
_DEST _CONSOLE
PRINT f; m; _FONT(a); _PRINTMODE(a)

PRINT "_NEWIMAGE without a mode inherits from the destination"
_DEST a
n = _NEWIMAGE(4, 4)
_DEST _CONSOLE
Show "inherited", n
_FREEIMAGE n

PRINT "save and restore"
_DEST b
_FONT 14
_PRINTMODE _KEEPBACKGROUND
f = _FONT(b): m = _PRINTMODE(b)
_FONT 8
_PRINTMODE _FILLBACKGROUND
t = _FONT: k = _PRINTMODE
_DEST _CONSOLE
PRINT "changed"; t; k
_DEST b
SELECT CASE m
    CASE 1: _PRINTMODE _KEEPBACKGROUND
    CASE 2: _PRINTMODE _ONLYBACKGROUND
    CASE ELSE: _PRINTMODE _FILLBACKGROUND
END SELECT
_FONT f
_DEST _CONSOLE
Show "restored", b

PRINT "text pages"
_PRINTMODE _FILLBACKGROUND, 0
Show "page 0 fill", 0
_PRINTMODE _KEEPBACKGROUND, 0
Show "page 0 keep", 0
_PRINTMODE _ONLYBACKGROUND, _CONSOLE
Show "console only", _CONSOLE

PRINT "font numbers on a 32-bit image"
FOR k = 7 TO 18
    _FONT 16, a
    _FONT k, a
    PRINT k; _FONT(a)
NEXT k

PRINT "invalid handles"
t = 77
t = _FONT(-999)
PRINT "font -999"; t
t = 77
t = _PRINTMODE(-999)
PRINT "printmode -999"; t
_FREEIMAGE b
t = 77
t = _FONT(b)
PRINT "font freed"; t
t = 77
t = _PRINTMODE(b)
PRINT "printmode freed"; t
_PRINTMODE _KEEPBACKGROUND, b
_FONT 8, b
PRINT "done"
SYSTEM

handler:
PRINT "error"; ERR
RESUME NEXT
