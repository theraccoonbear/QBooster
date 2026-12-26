' SOUND over the default raw queue: _SNDRAW plays DC 0.25 and the sound's frames are summed with it
' dc: 0.25
' ref: mix_ref_sound
$CONSOLE:ONLY
SOUND WAIT
SOUND 440, 4, .5, 0, 4
SOUND RESUME
FOR i = 1 TO 14400
    _SNDRAW .25
NEXT
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .5
SYSTEM
