' SOUND with a frequency and a duration: the default square wave at the default volume, centred
$CONSOLE:ONLY
SOUND WAIT
SOUND 440, 6
SOUND 261.63, 4
SOUND 37, 8
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
