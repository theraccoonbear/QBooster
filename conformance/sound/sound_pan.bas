' SOUND pan argument: hard left, hard right, centre, between, and the pan staying set
$CONSOLE:ONLY
SOUND WAIT
SOUND 440, 3, .8, -1
SOUND 440, 3, .8, 1
SOUND 440, 3, .8, 0
SOUND 440, 3, .8, .3
SOUND 440, 3
SOUND 440, 3, .8, -.75
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
