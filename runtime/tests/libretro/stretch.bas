' libretro: under $RESIZE:STRETCH the pointer is the screen pixel under it, also after a SCREEN of another shape, when the window libqb would have is larger than the screen
$CONSOLE
$RESIZE:STRETCH
DIM n AS LONG
SCREEN _NEWIMAGE(640, 480, 32): _DISPLAY
SCREEN _NEWIMAGE(320, 200, 32): _DEST _CONSOLE
DO UNTIL _MOUSEBUTTON(1) OR n > 300
    n = n + 1: _DISPLAY
    DO WHILE _MOUSEINPUT: LOOP
LOOP
PRINT "window"; _SCALEDWIDTH; _SCALEDHEIGHT; "mouse"; _MOUSEX; _MOUSEY
SYSTEM
