' PLAY envelope: Q ramp, / attack, backslash decay, ^ sustain, _ release
$CONSOLE:ONLY
SOUND WAIT
PLAY "MB T240 L4 Q0 C Q50 C Q100 C Q0 /30 C /0 \30 C \0 ^50 C ^100 _40 C"
SOUND RESUME
DO WHILE PLAY(0) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
