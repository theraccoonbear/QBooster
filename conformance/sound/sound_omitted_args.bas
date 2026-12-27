' SOUND with omitted optional arguments between the given ones
$CONSOLE:ONLY
SOUND WAIT
SOUND 440, 3, , -.5
SOUND 440, 3, .3, , 4
SOUND 440, 3, , , 3
SOUND 440, 3, , , , .5
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
