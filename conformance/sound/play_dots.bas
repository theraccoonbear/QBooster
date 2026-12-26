' PLAY dotted notes and rests: one, two and three dots, and dotted notes with their own length
$CONSOLE:ONLY
SOUND WAIT
PLAY "MB T240 L4 C. C.. C... P4. P.. C8. D16.. N40."
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
