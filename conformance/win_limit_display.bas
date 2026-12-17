' _LIMIT 60 with a frame drawn and presented by _DISPLAY in a shown 320x240 window each time: 120 frames take 2 s (119 periods after the loop's first frame, which re-seeds), timed with TIMER(.001) and printed as booleans with a wide margin (1.9 to 4 s). The upper bound holds only where the host's sleep returns close to the time asked for (fine-sleep; #277); win_limit_display_short checks the rate on every host.
' requires: fine-sleep
' window
$CONSOLE
DIM t AS DOUBLE, d AS DOUBLE, i AS INTEGER
SCREEN _NEWIMAGE(320, 240, 32)
_LIMIT 60
_DELAY .1
t = TIMER(.001)
FOR i = 1 TO 120
    LINE (0, 0)-(319, 239), _RGB32(i * 2, 0, 255 - i * 2), BF
    _DISPLAY
    _LIMIT 60
NEXT i
d = TIMER(.001) - t
IF d < 0 THEN d = d + 86400
_DEST _CONSOLE
PRINT "120 presented frames at 60"; d >= 1.9; d < 4
SYSTEM
