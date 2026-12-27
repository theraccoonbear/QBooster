' PLAY with two strings: voices 0 and 1 play together
$CONSOLE:ONLY
PLAY "MB T120 L4 O3 C E G O4 C", "MB T120 L4 O4 E G O5 C E"
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
