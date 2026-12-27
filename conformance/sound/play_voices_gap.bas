' PLAY with strings left out between commas (one statement: qb64pe's streams keep no gapless order across multi-voice statements)
$CONSOLE:ONLY
a$ = "MB T100 L4 O4 C D E F"
PLAY a$, , "MB T100 L4 O3 G A B O4 C", "MB T100 L2 O5 E G"
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
