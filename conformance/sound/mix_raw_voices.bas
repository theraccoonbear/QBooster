' Two voices (one PLAY with two strings) over the default raw queue, made before the voices (the engine adds the stream made last first, so the sum of the voices is added to the raw samples)
' dc: 0.25
' ref: mix_ref_voices
$CONSOLE:ONLY
_SNDRAW .25
PLAY "MB T120 L4 O3 C E G", "MB T120 L4 O4 G E C"
FOR i = 1 TO 79999
    _SNDRAW .25
NEXT
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .5
SYSTEM
