' SOUND waveform 2 (sawtooth); the parameter sets the decay
$CONSOLE:ONLY
SOUND WAIT
SOUND 330, 4, 1, 0, 2
SOUND 330, 4, 1, 0, 2, 0.5
SOUND 330, 4, 0.8, 0, 2, 1
SOUND RESUME
DO WHILE PLAY(0) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
