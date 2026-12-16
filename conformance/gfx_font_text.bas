' _FONT n on text pages, the console and 32-bit images: a SCREEN page changes every page, the console only itself; sizes are unchanged; fonts that fail
$CONSOLE:ONLY
Dim er As Long, h As Long, f As Long, i As Long
On Error GoTo e
PRINT "init"; _FONT; _FONT(0); _FONT(1); _FONT(_CONSOLE); _WIDTH(0); _HEIGHT(0); _WIDTH(_CONSOLE); _HEIGHT(_CONSOLE)
_DEST 0
_FONT 8
f = _FONT
_DEST _CONSOLE
PRINT "dest 0, font 8"; f; _FONT; _FONT(0); _FONT(1); _FONT(7); _FONT(_CONSOLE); _WIDTH(0); _HEIGHT(0); _WIDTH(7); _HEIGHT(7)
_FONT 14
PRINT "console 14"; _FONT; _FONT(0); _FONT(1); _FONT(_CONSOLE)
_FONT 8, 1
PRINT "page 1, font 8"; _FONT; _FONT(0); _FONT(1); _FONT(7)
_FONT 9, 3
PRINT "page 3, font 9"; _FONT; _FONT(0); _FONT(7)
_FONT 17, 5
PRINT "page 5, font 17"; _FONT; _FONT(0); _FONT(7)
_FONT 15, _CONSOLE
PRINT "console 15"; _FONT; _FONT(0)
_FONT 8, 20
PRINT "new page"; _FONT(20); _FONT(0); _FONT(21)
For h = 0 To 20
    er = 0
    _FONT h, 2
    PRINT h; _FONT(2); er
Next
For h = 0 To 20
    er = 0
    _FONT h
    PRINT "console"; h; _FONT; er
Next
er = 0: _FONT -1: PRINT "negative"; er
er = 0: _FONT 16, -1: PRINT "bad handle"; er
er = 0: _FONT 16, -99: PRINT "bad handle"; er
i = _NEWIMAGE(8, 8, 32)
er = 0: _FONT 9, i: PRINT "9 on 32 bit"; er; _FONT(i)
er = 0: _FONT 15, i: PRINT "15 on 32 bit"; er; _FONT(i)
er = 0: _FONT 17, i: PRINT "17 on 32 bit"; er; _FONT(i)
er = 0: _FONT 14, i: PRINT "14 on 32 bit"; er; _FONT(i)
_DEST 0
_FONT 16
f = _FONT
_DEST _CONSOLE
PRINT "restored"; f; _FONT(0); _FONT(7); _FONT
_DEST 0
f = _FONT
_FONT f
_DEST _CONSOLE
PRINT "same"; f; _FONT(0)
SYSTEM
e:
er = Err
Resume Next
