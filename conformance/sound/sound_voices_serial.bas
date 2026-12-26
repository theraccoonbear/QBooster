' A voice's sounds follow each other while the other voices play together with them
$CONSOLE:ONLY
SOUND WAIT
SOUND 220, 3, .4, -.5, 1, 0, 0
SOUND 440, 3, .4, .5, 1, 0, 0
SOUND 330, 2, .4, 0, 4, 0, 1
SOUND 660, 2, .4, 0, 4, 0, 1
SOUND 880, 2, .4, 0, 4, 0, 1
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
