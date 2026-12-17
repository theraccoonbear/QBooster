' A program without $CONSOLE: no console image (_CONSOLE is -1, _DEST _CONSOLE fails), startup handles, PRINT to the screen page, results through /dev/stdout
' window
' requires: posix-paths
$SCREENHIDE
PRINT "first statement, to the screen page"
DIM SHARED f AS INTEGER
DIM img AS LONG
ON ERROR GOTO handler
f = FREEFILE
OPEN "/dev/stdout" FOR APPEND AS #f
PRINT #f, _DEST; _SOURCE; _DISPLAY; _CONSOLE
PRINT #f, _WIDTH; _HEIGHT; _AUTODISPLAY
PRINT "to the screen page"
PRINT #f, "after PRINT"
_CONSOLE ON
PRINT #f, _CONSOLE; _DEST
_DEST _CONSOLE
PRINT #f, _DEST
_SOURCE _CONSOLE
PRINT #f, _SOURCE
_CONSOLE OFF
PRINT #f, _CONSOLE
img = _NEWIMAGE(320, 240, 32)
PRINT #f, img
SCREEN img
PRINT #f, _DEST; _SOURCE; _DISPLAY; _CONSOLE; _WIDTH; _HEIGHT
_DISPLAY
PRINT #f, _AUTODISPLAY
PRINT #f, _NEWIMAGE(8, 8, 32)
CLOSE #f
SYSTEM

handler:
PRINT #f, "error"; ERR
RESUME NEXT
