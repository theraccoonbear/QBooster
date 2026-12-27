' _TITLE and _TITLE$ in a program with a window: before the screen exists, after it, after _DISPLAY and with $SCREENHIDE
' window
$CONSOLE
$SCREENHIDE
DIM img AS LONG, s AS STRING
_TITLE "before the screen"
_DEST _CONSOLE
PRINT "["; _TITLE$; "]"
img = _NEWIMAGE(64, 48, 32)
SCREEN img
_TITLE "after SCREEN"
_DEST _CONSOLE
PRINT "["; _TITLE$; "]"
_DEST img
CLS
PSET (3, 3), _RGB32(255, 0, 0)
_DISPLAY
_TITLE "after _DISPLAY"
s = _TITLE$
_SCREENSHOW
_TITLE s + " and shown"
_DISPLAY
_DEST _CONSOLE
PRINT "["; _TITLE$; "]"
_TITLE ""
PRINT "["; _TITLE$; "]"
SYSTEM
