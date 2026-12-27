' PLAY Y waveform parameters on the waveforms that use them: attack, decay, sustain, release and the pulse duty cycle
$CONSOLE:ONLY
SOUND WAIT
PLAY "MB T240 L4 @1 Y30 C @2 Y30 C @3 Y30 C @4 Y30 C @9 Y10 C Y90 C"
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
