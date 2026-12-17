' A program without $CONSOLE in a shown window: startup handles, _CONSOLE, _DISPLAY ends automatic display; results through /dev/stdout
' window
' requires: posix-paths
PRINT "first statement, to the screen page"
DIM f AS INTEGER
f = FREEFILE
OPEN "/dev/stdout" FOR APPEND AS #f
PRINT #f, _DEST; _SOURCE; _DISPLAY; _CONSOLE; _AUTODISPLAY
SCREEN _NEWIMAGE(64, 48, 32)
PRINT #f, _DEST; _DISPLAY; _AUTODISPLAY
PSET (3, 4), _RGB32(10, 20, 30)
_DISPLAY
PRINT #f, _AUTODISPLAY; HEX$(POINT(3, 4))
_AUTODISPLAY
PRINT #f, _AUTODISPLAY
CLOSE #f
SYSTEM
