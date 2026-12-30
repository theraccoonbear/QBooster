' PLAY X with VARPTR$ and MB: a string alone, with text before and after it, in lower case, twice in one PLAY, strings that name strings, an empty and a never assigned string, a fixed-length string, an element of a string array; tempo, octave, length and style go in and come out
$CONSOLE:ONLY
DIM a AS STRING, inner AS STRING, middle AS STRING, outer AS STRING, e AS STRING, never AS STRING
DIM fx AS STRING * 8, arr(3) AS STRING
SOUND WAIT
a = "O4 L16 C D E"
PLAY "MB T200 X" + VARPTR$(a)
PLAY "O3 L8 G X" + VARPTR$(a) + " F G"
PLAY "x" + VARPTR$(a) + "X" + VARPTR$(a) + ";A"
inner = "> C32 D32 <"
middle = "ML E X" + VARPTR$(inner) + " F MS"
outer = "O2 X" + VARPTR$(middle) + " G X" + VARPTR$(inner) + " T150"
PLAY "L16 X" + VARPTR$(outer) + " A B X" + VARPTR$(middle)
PLAY "MN C D"
e = ""
PLAY "C X" + VARPTR$(e) + " D X" + VARPTR$(never) + " E"
fx = "E F+ G"
arr(2) = "L32 A B- A"
PLAY "X" + VARPTR$(fx) + " X" + VARPTR$(arr(2)) + " C"
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
