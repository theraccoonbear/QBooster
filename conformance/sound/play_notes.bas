' PLAY notes A to G in two octaves, upper and lower case
$CONSOLE:ONLY
SOUND WAIT
PLAY "MB O3 CDEFGAB O4 cdefgab"
SOUND RESUME
DO WHILE PLAY(0) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
