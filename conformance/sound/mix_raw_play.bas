' PLAY over the default raw queue
' dc: 0.25
' ref: mix_ref_play
$CONSOLE:ONLY
SOUND WAIT
PLAY "MB T120 L4 O3 C E G"
SOUND RESUME
FOR i = 1 TO 80000
    _SNDRAW .25
NEXT
DO WHILE PLAY(0) > 0
    _DELAY .01
LOOP
_DELAY .5
SYSTEM
