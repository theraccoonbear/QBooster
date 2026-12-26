' The sounds of mix_raw_play without the raw samples
$CONSOLE:ONLY
SOUND WAIT
PLAY "MB T120 L4 O3 C E G"
SOUND RESUME
DO WHILE PLAY(0) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
