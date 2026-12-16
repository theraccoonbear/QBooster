' _KEYHIT codes with control or alt held: control with a letter, with shift and a letter, with j, digits, ] \ - and space; alt with letters, digits and punctuation; the arrows and F keys under both; input injected (docs/adr/1055-*.md), read until the release of Escape
' window
$CONSOLE
DIM k AS LONG, n AS LONG, c AS LONG, s AS STRING
'> wait ready
'> down Control_L
'> tap a
'> tap j
'> tap m
'> tap z
'> tap 1
'> tap 2
'> tap 6
'> tap 8
'> tap bracketright
'> tap backslash
'> tap minus
'> tap space
'> tap Return
'> tap BackSpace
'> tap Left
'> tap F5
'> down Shift_L
'> tap a
'> tap z
'> up Shift_L
'> up Control_L
'> down Control_R
'> tap c
'> up Control_R
'> down Alt_L
'> tap a
'> tap z
'> tap 1
'> tap minus
'> tap space
'> tap Right
'> tap F4
'> up Alt_L
'> down Alt_R
'> tap x
'> up Alt_R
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
