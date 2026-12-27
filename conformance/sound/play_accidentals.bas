' PLAY sharps and flats: # + and - after a note
$CONSOLE:ONLY
SOUND WAIT
PLAY "MB L16 C# D# F# G# A# C+ D+ E+ F+ G+ A+ B+ D- E- G- A- B- C- F-"
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
