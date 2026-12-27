' The sounds of mix_raw_stereo without the raw samples
$CONSOLE:ONLY
SOUND WAIT
SOUND 330, 5, .5, -1, 1
SOUND 660, 3, .5, 1, 3
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
