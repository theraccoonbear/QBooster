' _WAVE with a frame count larger than the array uses the array's length
$CONSOLE:ONLY
DIM w(0 TO 7) AS _BYTE
w(0) = 127: w(1) = 90: w(2) = 0: w(3) = -90: w(4) = -128: w(5) = -90: w(6) = 0: w(7) = 90
_WAVE 3, w(), 1000
SOUND WAIT
SOUND 500, 5, 1, 0, 10, 0, 3
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
