' _LIMIT 60 with a frame drawn and presented by _DISPLAY in a shown 320x240 window each time, on any host: 60 frames take at least 59 periods (.983 s after the loop's first frame, which re-seeds; the case accepts .96 s or more), timed with TIMER(.001) and printed as booleans. The upper bound of 8 s only catches a gross error: on the macos-latest runner, where a short sleep takes tens of ms, the frames of _LIMIT 60 come further apart than 1/60 s (#209, #277).
' window
$CONSOLE
DIM t AS DOUBLE, d AS DOUBLE, i AS INTEGER
SCREEN _NEWIMAGE(320, 240, 32)
_LIMIT 60
_DELAY .1
t = TIMER(.001)
FOR i = 1 TO 60
    LINE (0, 0)-(319, 239), _RGB32(i * 4, 0, 255 - i * 4), BF
    _DISPLAY
    _LIMIT 60
NEXT i
d = TIMER(.001) - t
IF d < 0 THEN d = d + 86400
_DEST _CONSOLE
PRINT "60 presented frames at 60"; d >= .96; d < 8
SYSTEM
