' SOUND volume argument: 0, 1, a fraction, and the volume staying set for later SOUNDs
$CONSOLE:ONLY
SOUND WAIT
SOUND 440, 3, 0
SOUND 440, 3, 1
SOUND 440, 3, .25
SOUND 440, 3
SOUND 440, 3, .75
SOUND 523, 3, .5
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
