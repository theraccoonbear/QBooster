' SOUND waveform 7 (brownian noise); the parameter is the generator's seed
$CONSOLE:ONLY
SOUND WAIT
SOUND 300, 4, 1, 0, 7, 77
SOUND 300, 4, 1, 0, 7, 4321
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
