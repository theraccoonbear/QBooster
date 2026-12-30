' PLAY X with MB reads the string when the PLAY runs: a string changed, shortened or emptied while its notes are still to be heard does not change them, and the next PLAY reads what it holds then (only longer strings are played again: qb64pe's X runs the old length of a string that got shorter)
$CONSOLE:ONLY
DIM a AS STRING, b AS STRING, c AS STRING, k AS STRING
SOUND WAIT
a = "L8 C D E"
c = "O3 L16 A B A B O4"
k = "X" + VARPTR$(a)
PLAY "MB T200 X" + VARPTR$(c) + k
c = ""
a = "L8 G F E D C"
PLAY k
b = "L16 A B A B G F E"
a = b
PLAY k + " X" + VARPTR$(b)
b = "C"
a = "O5 L16 C D E F G A O4 P8" + a
PLAY k + " E"
a = ""
b = ""
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
