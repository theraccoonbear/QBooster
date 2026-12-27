' SOUND on the four voices started together: the frames are summed
$CONSOLE:ONLY
SOUND WAIT
SOUND 220, 6, .25, -1, 1, 0, 0
SOUND 330, 6, .25, -.3, 2, 0, 1
SOUND 440, 4, .25, .3, 3, 0, 2
SOUND 550, 8, .25, 1, 4, 0, 3
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
