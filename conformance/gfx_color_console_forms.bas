' COLOR on the console in every form: foreground, foreground and background, background only, a trailing border argument, an explicit _CONSOLE destination, and a graphics screen with _DEST _CONSOLE; qb64pe writes ESC[38;5;Nm and ESC[48;5;Nm and keeps _DEFAULTCOLOR and _BACKGROUNDCOLOR of the console at 7 and 0
$CONSOLE:ONLY
DIM i AS INTEGER, c AS LONG
PRINT "fg"
COLOR 1
PRINT "x"
PRINT "fg, bg"
COLOR 2, 3
PRINT "x"
PRINT "bg only"
COLOR , 4
PRINT "x"
PRINT "fg and empty bg"
COLOR 5,
PRINT "x"
PRINT "border ignored"
COLOR 6, 7, 8
PRINT "x"
COLOR , , 9
PRINT "x"
COLOR 10, , 11
PRINT "x"
PRINT "expressions"
i = 12
COLOR i + 1, i - 12
PRINT "x"
COLOR 3.5, 4.5
PRINT "x"
COLOR 2.5
PRINT "x"
PRINT "console destination"
c = _CONSOLE
_DEST c
COLOR 13, 14
_DEST _CONSOLE
PRINT "x"
PRINT _DEFAULTCOLOR; _BACKGROUNDCOLOR
PRINT _DEFAULTCOLOR(c); _BACKGROUNDCOLOR(c)
SYSTEM
