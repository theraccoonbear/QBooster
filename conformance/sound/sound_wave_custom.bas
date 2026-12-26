' SOUND waveform 10 (the default custom waveform, one cycle of a sine of 256 frames)
$CONSOLE:ONLY
SOUND WAIT
SOUND 330, 4, 1, 0, 10
SOUND 110, 4, .6, .5, 10
SOUND 4000, 3, 1, 0, 10
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
