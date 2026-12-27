' Each voice keeps its own tempo, octave, length and volume through a string
$CONSOLE:ONLY
PLAY "MB T200 O3 L8 V5 C D E O4 L4 V20 C T100 L16 D E F", "MB T90 O5 L4 V12 C D O3 L8 E F V3 G", "MB T150 O4 L16 V8 C D E F L8 G A V30 B"
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
