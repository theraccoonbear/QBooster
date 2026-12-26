' PLAY with several strings does not wait for the music (MF)
$CONSOLE:ONLY
PLAY "T240 L8 C D E F G A B O5 C", "T240 L8 O3 C G C G C G C G"
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
