' The sounds of mix_raw_voices without the raw samples
$CONSOLE:ONLY
PLAY "MB T120 L4 O3 C E G", "MB T120 L4 O4 G E C"
DO WHILE PLAY(0) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
