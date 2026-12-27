' PLAY strings with spaces, semicolons, lower case and unusual spacing between commands
$CONSOLE:ONLY
SOUND WAIT
PLAY "MB;T240;L8;;C D;e f ;g"
PLAY "mb t240 o3 l16 cdef gabo4c"
PLAY "MB T 240 L 8 O 3 C"
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
