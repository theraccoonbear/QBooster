' A _WAVE shape played from PLAY with W10
$CONSOLE:ONLY
DIM w(0 TO 7) AS _BYTE
w(0) = 0: w(1) = 100: w(2) = 127: w(3) = 100: w(4) = 0: w(5) = -40: w(6) = -80: w(7) = -40
_WAVE 0, w()
_WAVE 1, w()
PLAY "MB T120 L4 W10 O3 C E G", "MB T120 L4 W10 O4 C E G"
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
