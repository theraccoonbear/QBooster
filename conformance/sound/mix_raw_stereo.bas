' A stereo raw stream under panned sounds
' dc: 0.25
' ref: mix_ref_stereo
$CONSOLE:ONLY
SOUND WAIT
SOUND 330, 5, .5, -1, 1
SOUND 660, 3, .5, 1, 3
SOUND RESUME
FOR i = 1 TO 26400
    _SNDRAW .25, .25
NEXT
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .5
SYSTEM
