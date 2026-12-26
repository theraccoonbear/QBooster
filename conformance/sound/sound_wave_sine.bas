' SOUND waveform 4 (sine); the parameter sets the release
$CONSOLE:ONLY
SOUND WAIT
SOUND 330, 4, 1, 0, 4
SOUND 330, 4, 1, 0, 4, 0.5
SOUND 330, 4, 1, 0, 4, 1
SOUND RESUME
DO WHILE PLAY(0) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
