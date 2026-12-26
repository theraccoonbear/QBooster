' PLAY MB and MF inside a string: MF returns after the foreground note
$CONSOLE:ONLY
SOUND WAIT
PLAY "MB T240 L8 C D MF E F MB G A"
SOUND RESUME
DO WHILE PLAY(0) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
