' PLAY waveform selection with @ and W: square, sawtooth, triangle, sine, pulse, custom
$CONSOLE:ONLY
SOUND WAIT
PLAY "MB T240 L8 @1 C @2 C @3 C @4 C @9 C @10 C W2 C w4 C"
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
