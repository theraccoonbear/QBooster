' PLAY with the noise waveforms and their seed set by Y (a seed below 100 truncates to 0, which is silent)
$CONSOLE:ONLY
SOUND WAIT
PLAY "MB T240 L8 @5 Y100 C @6 Y100 C @7 Y100 C @5 Y50 C"
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
