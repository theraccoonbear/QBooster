' SOUND waveform 1 (square) with waveform parameters: the parameter sets the attack
$CONSOLE:ONLY
SOUND WAIT
SOUND 440, 4, 1, 0, 1
SOUND 440, 4, 1, 0, 1, 0.5
SOUND 440, 4, 1, 0, 1, 1
SOUND 440, 4, 1, 0, 1, 0.1
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
