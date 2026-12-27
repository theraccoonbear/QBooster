' _SCREENX, _SCREENY and _WINDOWHANDLE in a program with a shown window: 0 as well (libqb reads them on Windows, the place also on macOS)
' window
$CONSOLE
SCREEN _NEWIMAGE(64, 48, 32)
_DISPLAY
_DEST _CONSOLE
DIM h AS _OFFSET, u AS _UNSIGNED _OFFSET, x AS LONG, s AS STRING
PRINT _SCREENX; _SCREENY; _WINDOWHANDLE
x = _SCREENX + _SCREENY * 2 + 3
PRINT x; -_SCREENX - 1; _SCREENY >= -1; _SCREENX <> _SCREENY
h = _WINDOWHANDLE: u = _WINDOWHANDLE
IF h = 0 AND u = 0 THEN PRINT "no handle" ELSE PRINT "a handle"
IF _WINDOWHANDLE THEN PRINT "true" ELSE PRINT "false"
s = "hwnd:" + _MK$(_OFFSET, _WINDOWHANDLE)
PRINT LEN(s); ASC(s, 6); ASC(s, 13)
SYSTEM
