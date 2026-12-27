' $SCREENHIDE after $SCREENSHOW hides the window again (qb64pe keeps the last of the two): _DISPLAY does nothing, so _AUTODISPLAY stays -1
' window
$CONSOLE
$SCREENSHOW
$SCREENHIDE
DIM a AS LONG
SCREEN _NEWIMAGE(64, 48, 32)
_DISPLAY
a = _AUTODISPLAY
_DEST _CONSOLE
PRINT a
SYSTEM
