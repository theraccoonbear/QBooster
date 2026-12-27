' PLAY octaves 0 to 7 with O, and the < and > limits (0 and 6)
$CONSOLE:ONLY
SOUND WAIT
PLAY "MB L32 O0 C O1 C O2 C O3 C O4 C O5 C O6 C O7 C"
PLAY "MB L32 O5 > C > C > C < < < C < C"
PLAY "MB L32 O1 < C < C < C > > C"
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
