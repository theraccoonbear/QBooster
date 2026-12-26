' Voice 0 PLAY statements in a SOUND WAIT window with SOUND on another voice: state kept between statements
$CONSOLE:ONLY
SOUND WAIT
PLAY "MB T200 O3 L8 V5 C D E"
SOUND 440, 5, .3, 0, 4, 0, 1
PLAY "MB C D E"
SOUND 660, 5, .3, 0, 4, 0, 1
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
