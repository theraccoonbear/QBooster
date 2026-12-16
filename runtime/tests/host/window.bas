' host handshake with a window: a frame, the window's events, the mouse, controllers, audio, full screen, _EXIT and automatic display in a wait; with --sdl2 the backend's SDL work runs on the host thread (poll budget 0)
' host: --budget 0 --expect-window
$CONSOLE
SCREEN _NEWIMAGE(64, 48, 32)
LINE (0, 0)-(63, 47), _RGB32(10, 20, 30), BF
_DEST _CONSOLE
PRINT "a"
_DISPLAY
PRINT "b"
k$ = INKEY$
PRINT "c"
m& = _MOUSEINPUT
x& = _MOUSEX
PRINT "d"
d& = _DEVICES
PRINT "e"
_SNDRAW 0
r# = _SNDRAWLEN
PRINT "f"
f& = _FULLSCREEN
e& = _EXIT
PRINT "g"
_AUTODISPLAY
_DELAY 0.1
PRINT "h"
SYSTEM 3
