' SOUND waveform staying set and switching between waveforms in a row
$CONSOLE:ONLY
SOUND WAIT
SOUND 440, 3, .6, 0, 3
SOUND 440, 3
SOUND 440, 3, , , 1
SOUND 440, 3, , , 9, .3
SOUND 440, 3, , , 4
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
