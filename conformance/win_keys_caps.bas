' _KEYHIT codes with Caps Lock on: letters alone and with shift, digits and punctuation, then Caps Lock off again; the Caps Lock key itself reports nothing; input injected (docs/adr/1055-*.md), read until the release of Escape
' window
$CONSOLE
DIM k AS LONG, n AS LONG, c AS LONG, s AS STRING
'> wait ready
'> tap Caps_Lock
'> tap a
'> tap z
'> tap 1
'> tap minus
'> down Shift_L
'> tap a
'> tap z
'> tap 1
'> up Shift_L
'> tap Caps_Lock
'> tap a
'> tap Escape
SCREEN _NEWIMAGE(64, 48, 32)
DO WHILE _MOUSEX = -1 AND n < 500: _DELAY 0.01: n = n + 1: LOOP
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
n = 0
DO
    k = _KEYHIT
    IF k THEN
        s = s + STR$(k)
        c = c + 1
        IF c MOD 10 = 0 THEN s = s + CHR$(10)
    ELSE
        _DELAY 0.01
        n = n + 1
    END IF
LOOP UNTIL k = -27 OR n > 1000
_DEST _CONSOLE
PRINT "complete"; n <= 1000; c
PRINT s
SYSTEM
