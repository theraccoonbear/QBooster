' PLAY X with MF: the notes of the string are handed over at its end, before the text after it
$CONSOLE:ONLY
DIM a AS STRING, b AS STRING
a = "O3 L4 C D"
b = "E X" + VARPTR$(a) + " F G"
PLAY "MF T200 X" + VARPTR$(a) + " E F"
PLAY "X" + VARPTR$(b) + " A"
PLAY "MB C D"
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
