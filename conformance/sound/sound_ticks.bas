' SOUND durations: 18.2 ticks a second, fractional ticks and a zero duration that plays nothing
$CONSOLE:ONLY
SOUND WAIT
SOUND 440, 18.2
SOUND 660, 0
SOUND 550, 0.5
SOUND 330, 2.5
SOUND 880, 1
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
