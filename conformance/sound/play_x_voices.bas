' PLAY with a string for each voice, each with X and = of its own
$CONSOLE:ONLY
DIM a AS STRING, b AS STRING, o AS INTEGER, l AS LONG
a = "L8 C D E F"
b = "L8 G A X" + VARPTR$(a)
o = 5: l = 16
PLAY "MB T200 X" + VARPTR$(a) + " G", "MB T200 O3 X" + VARPTR$(b), "MB T200 O=" + VARPTR$(o) + " L=" + VARPTR$(l) + " C D X" + VARPTR$(b) + " E"
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
