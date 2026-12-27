' SOUND waveform 8 (LFSR noise, seeded from the clock): its length, and its parameter (the clock rate) accepted. Samples are not compared.
$CONSOLE:ONLY
DIM x AS DOUBLE
SOUND WAIT
SOUND 440, 18.2, .5, 0, 8
SOUND 880, 9.1, .5, 0, 8, 12000
SOUND RESUME
x = PLAY(0)
PRINT "one and a half seconds:"; x > 1.3; x <= 1.5
SYSTEM
