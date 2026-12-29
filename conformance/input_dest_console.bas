' INPUT and LINE INPUT of a program with a console and a screen read the console's lines while _DEST is _CONSOLE, and store nothing on the screen
' requires: console-input
' window
$CONSOLE
'< Ada
'< 3,four five
'<
DIM s AS STRING, n AS LONG
SCREEN 13
_DEST _CONSOLE
LINE INPUT "name: ", s
PRINT "["; s; "]"
INPUT "two"; n, s
PRINT n; "["; s; "]"
LINE INPUT s
PRINT "["; s; "]"
_DEST 0
n = 0
FOR y = 0 TO 199
    FOR x = 0 TO 319
        IF POINT(x, y) THEN n = n + 1
    NEXT
NEXT
_DEST _CONSOLE
PRINT "pixels"; n
SYSTEM
