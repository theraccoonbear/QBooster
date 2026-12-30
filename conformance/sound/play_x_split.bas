' PLAY X in the middle of a command: the string goes on with the command before it, so it can hold its number, its sharp or its dot, and an empty one ends it; notes started together with a comma and the notes after them in another string
$CONSOLE:ONLY
DIM three AS STRING, sharp AS STRING, dot AS STRING, e AS STRING, n AS STRING, chord AS STRING, more AS STRING
SOUND WAIT
three = "3"
PLAY "MB T200 L8 O X" + VARPTR$(three) + " C D"
PLAY "O4 L1 X" + VARPTR$(three) + " C D"
sharp = "#"
dot = "."
e = ""
PLAY "L8 C X" + VARPTR$(sharp) + " C X" + VARPTR$(dot) + " C X" + VARPTR$(e) + " D"
n = "40"
PLAY "N X" + VARPTR$(n) + " P X" + VARPTR$(three) + " V X" + VARPTR$(three) + " C V50"
chord = "C, E,"
more = "G, > C <"
PLAY "X" + VARPTR$(chord) + " X" + VARPTR$(more) + " D"
PLAY "C, X" + VARPTR$(more) + " E, X" + VARPTR$(chord) + " G"
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
