' The sounds of mix_raw_sound without the raw samples
$CONSOLE:ONLY
SOUND WAIT
SOUND 440, 4, .5, 0, 4
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
