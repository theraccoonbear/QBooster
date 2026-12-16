' host handshake with a window: qbrt_host_stop ends a program that shows frames forever, and its shutdown closes the window (on the host thread with --sdl2)
' host: --stop-after 3 --expect-window
$CONSOLE
DIM i AS LONG
SCREEN _NEWIMAGE(64, 48, 32)
DO
    LINE (0, 0)-(63, 47), _RGB32(i, 20, 30), BF
    i = i + 1
    _DEST _CONSOLE
    PRINT "frame"
    _DEST 0
    _DISPLAY
LOOP
