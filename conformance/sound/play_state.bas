' PLAY state kept between statements: octave, length, tempo, volume, waveform and style
$CONSOLE:ONLY
SOUND WAIT
PLAY "MB T240 O2 L16 V60 @3 MS"
PLAY "CDEFGAB"
PLAY "O5 L8 ML"
PLAY "CDE"
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
