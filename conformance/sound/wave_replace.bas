' A second _WAVE replaces the first and restarts the phase
$CONSOLE:ONLY
DIM a(0 TO 3) AS _BYTE, b(0 TO 5) AS _BYTE
a(0) = 120: a(1) = 0: a(2) = -120: a(3) = 0
b(0) = 50: b(1) = 100: b(2) = 50: b(3) = -50: b(4) = -100: b(5) = -50
_WAVE 0, a()
SOUND WAIT
SOUND 440, 3, 1, 0, 10
_WAVE 0, b()
SOUND 440, 3, 1, 0, 10
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
