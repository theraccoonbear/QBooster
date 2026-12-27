' SOUND waveform 5 (white noise); the parameter is the generator's seed
$CONSOLE:ONLY
SOUND WAIT
SOUND 300, 4, 1, 0, 5, 77
SOUND 300, 4, 1, 0, 5, 4321
SOUND 300, 4, 1, 0, 5, 1
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
