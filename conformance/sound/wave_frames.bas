' _WAVE with a frame count: only the first frames of the array are used
$CONSOLE:ONLY
DIM w(0 TO 63) AS _BYTE
FOR i = 0 TO 63
    w(i) = i * 2
NEXT
_WAVE 2, w(), 10
SOUND WAIT
SOUND 330, 5, 1, 0, 10, 0, 2
SOUND RESUME
DO WHILE PLAY(0) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
