' _CLIPBOARD$ and _CLIPBOARDIMAGE in a program with a window: each replaces the other, the last text stays readable
' window
' clipboard
$CONSOLE
DIM h AS LONG, c AS LONG
SCREEN _NEWIMAGE(40, 30, 32)
_DISPLAY
_DEST _CONSOLE
PRINT "start: ["; _CLIPBOARD$; "]"; _CLIPBOARDIMAGE
_CLIPBOARD$ = "text"
PRINT "text: ["; _CLIPBOARD$; "]"; _CLIPBOARDIMAGE
h = _NEWIMAGE(2, 1, 32)
_DEST h
_DONTBLEND
PSET (0, 0), _RGBA32(1, 2, 3, 200)
_DEST _CONSOLE
_CLIPBOARDIMAGE = h
c = _CLIPBOARDIMAGE
PRINT "image:"; c < -1; _WIDTH(c); _HEIGHT(c);
_SOURCE c
PRINT HEX$(POINT(0, 0)); " "; HEX$(POINT(1, 0))
PRINT "text after image: ["; _CLIPBOARD$; "]"; _CLIPBOARDIMAGE < -1
_CLIPBOARD$ = "newer"
PRINT "newer: ["; _CLIPBOARD$; "]"; _CLIPBOARDIMAGE
_CLIPBOARDIMAGE = 0
c = _CLIPBOARDIMAGE
PRINT "screen:"; _WIDTH(c); _HEIGHT(c)
_CLIPBOARD$ = "a" + CHR$(0) + "b"
_CLIPBOARDIMAGE = h
PRINT "NUL before an image:"; LEN(_CLIPBOARD$)
_CLIPBOARD$ = "a" + CHR$(0) + "b"
PRINT "NUL:"; LEN(_CLIPBOARD$); LEN(_CLIPBOARD$)
_CLIPBOARD$ = CHR$(0) + "b"
PRINT "NUL first:"; LEN(_CLIPBOARD$); LEN(_CLIPBOARD$)
_CLIPBOARD$ = "kept"
_CLIPBOARD$ = ""
PRINT "empty:"; LEN(_CLIPBOARD$)
t$ = "caf" + CHR$(195) + CHR$(169) + CHR$(13) + CHR$(10) + CHR$(255) + CHR$(128) + "end"
_CLIPBOARD$ = t$
PRINT "bytes:"; _CLIPBOARD$ = t$
t$ = STRING$(300000, "b") + "end"
_CLIPBOARD$ = t$
PRINT "long:"; LEN(_CLIPBOARD$); _CLIPBOARD$ = t$
_CLIPBOARDIMAGE = 5
c = _CLIPBOARDIMAGE
PRINT "page 5:"; _WIDTH(c); _HEIGHT(c)
SYSTEM
