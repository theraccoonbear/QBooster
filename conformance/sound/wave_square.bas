' _WAVE: a square wave from a _BYTE array, voice 0
$CONSOLE:ONLY
DIM w(0 TO 15) AS _BYTE
FOR i = 0 TO 7
    w(i) = 100
    w(i + 8) = -100
NEXT
_WAVE 0, w()
SOUND WAIT
SOUND 300, 4, 1, 0, 10
SOUND 1200, 3, .5, 0, 10
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
