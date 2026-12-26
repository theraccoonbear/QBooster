' _WAVE: a saw ramp over 32 bytes on voice 1; voice 0 keeps the default sine
$CONSOLE:ONLY
DIM w(1 TO 32) AS _BYTE
FOR i = 1 TO 32
    w(i) = (i - 16) * 7
NEXT
_WAVE 1, w()
SOUND WAIT
SOUND 440, 5, .5, -.5, 10, 0, 1
SOUND 440, 5, .5, .5, 10, 0, 0
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
