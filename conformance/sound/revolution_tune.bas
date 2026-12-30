' the sounds of REVOLUTION (apps/revolution): its tune by PLAY X with VARPTR$ after O + STR$, waits of SOUND 32000, which are silent and keep their length, two steps of the march and the scale of INVASION
$CONSOLE:ONLY
YANKEE$ = "L10 > CC D E C E L5 D L10 CC DE L5 C < B > L10 CC D E F E D C < B G A B L5 >C C"
SCALE$ = "L10 FEDC < BA L5 G"
SOUND WAIT
PLAY "MB"
PLAY "O" + STR$(2)
PLAY "X" + VARPTR$(YANKEE$)
SOUND 32000, .75
SOUND 37, 2
SOUND 32000, 1.5
SOUND 32000, 6
SOUND 37, 2
SOUND 32000, 1.5
PLAY "O" + STR$(2)
PLAY "X" + VARPTR$(SCALE$)
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
