' SOUND waveform 9 (pulse); the parameter is the duty cycle
$CONSOLE:ONLY
SOUND WAIT
SOUND 330, 4, 1, 0, 9
SOUND 330, 4, 1, 0, 9, 0.1
SOUND 330, 4, 1, 0, 9, 0.9
SOUND 330, 4, 1, 0, 9, 0
SOUND 330, 4, 1, 0, 9, 1
SOUND RESUME
DO WHILE PLAY(0) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
