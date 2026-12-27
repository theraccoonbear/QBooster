' SOUND with a voice argument: voice 1 alone, with its own volume, pan and waveform
$CONSOLE:ONLY
SOUND WAIT
SOUND 440, 4, .8, -.5, 2, 0, 1
SOUND 660, 4, 1, .5, 4, 0, 1
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
