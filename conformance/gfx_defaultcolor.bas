' _DEFAULTCOLOR and _BACKGROUNDCOLOR with and without an image handle: console, text pages, 32-bit images after COLOR forms, handles that fail, the _UNSIGNED LONG result
$CONSOLE:ONLY
Dim i As Long, h As Long, er As Long
Dim v As _Unsigned Long, b As _Unsigned Long
On Error GoTo e
PRINT "console"; _DEFAULTCOLOR; _BACKGROUNDCOLOR; _DEFAULTCOLOR(_CONSOLE); _BACKGROUNDCOLOR(_CONSOLE)
For h = -10 To 9
    er = 0: v = 99: b = 99
    v = _DEFAULTCOLOR(h)
    b = _BACKGROUNDCOLOR(h)
    PRINT h; v; b; er
Next
For h = 8 To 12
    PRINT h; _DEFAULTCOLOR(h); _BACKGROUNDCOLOR(h)
Next
h = 100: er = 0: v = 99: v = _DEFAULTCOLOR(h): PRINT "page 100"; v; er
h = -100: er = 0: v = 99: v = _DEFAULTCOLOR(h): PRINT "image -100"; v; er
h = -100: er = 0: b = 99: b = _BACKGROUNDCOLOR(h): PRINT "image -100"; b; er
_DEST 0
v = _DEFAULTCOLOR: b = _BACKGROUNDCOLOR
_DEST _CONSOLE
PRINT "dest 0"; v; b
i = _NEWIMAGE(8, 8, 32)
PRINT "new"; _DEFAULTCOLOR(i); _BACKGROUNDCOLOR(i); _DEFAULTCOLOR; _BACKGROUNDCOLOR
_DEST i
v = _DEFAULTCOLOR: b = _BACKGROUNDCOLOR
_DEST _CONSOLE
PRINT "dest image"; v; b
_DEST i
COLOR _RGB32(1, 2, 3), _RGB32(4, 5, 6)
v = _DEFAULTCOLOR: b = _BACKGROUNDCOLOR
_DEST _CONSOLE
PRINT "both"; Hex$(v); Hex$(b); Hex$(_DEFAULTCOLOR(i)); Hex$(_BACKGROUNDCOLOR(i))
_DEST i
COLOR _RGBA32(1, 2, 3, 128), _RGBA32(4, 5, 6, 7)
_DEST _CONSOLE
PRINT "alpha"; Hex$(_DEFAULTCOLOR(i)); Hex$(_BACKGROUNDCOLOR(i))
_DEST i
COLOR , _RGB32(9)
_DEST _CONSOLE
PRINT "background only"; Hex$(_DEFAULTCOLOR(i)); Hex$(_BACKGROUNDCOLOR(i))
_DEST i
COLOR _RGB32(255, 0, 0)
_DEST _CONSOLE
PRINT "foreground only"; Hex$(_DEFAULTCOLOR(i)); Hex$(_BACKGROUNDCOLOR(i))
_DEST i
COLOR 5, 3
_DEST _CONSOLE
PRINT "indexes"; Hex$(_DEFAULTCOLOR(i)); Hex$(_BACKGROUNDCOLOR(i))
_DEST _CONSOLE
_SOURCE i
PRINT "source is not used"; _DEFAULTCOLOR; _BACKGROUNDCOLOR
_SOURCE _CONSOLE
v = _DEFAULTCOLOR(i) + 1
PRINT "arithmetic"; v; _DEFAULTCOLOR(i) \ 2; _DEFAULTCOLOR(i) = _DEFAULTCOLOR(i); _DEFAULTCOLOR(i) > _BACKGROUNDCOLOR(i)
_FREEIMAGE i
er = 0: v = 99: v = _DEFAULTCOLOR(i): PRINT "freed"; v; er
er = 0: b = 99: b = _BACKGROUNDCOLOR(i): PRINT "freed"; b; er
PRINT "done"
SYSTEM
e:
er = Err
Resume Next
