' _KEYHIT codes with a shift key held: letters, digits and punctuation give their shifted characters, space, Return, BackSpace, Delete, the arrows and F keys do not change; Tab and the alt keys report nothing; a letter released after shift is pressed reports the shifted release; input injected (docs/adr/1055-*.md), read until the release of Escape
' window
$CONSOLE
DIM k AS LONG, n AS LONG, c AS LONG, s AS STRING
'> wait ready
'> down Shift_L
'> tap a
'> tap m
'> tap z
'> tap 0
'> tap 1
'> tap 2
'> tap 3
'> tap 4
'> tap 5
'> tap 6
'> tap 7
'> tap 8
'> tap 9
'> tap grave
'> tap minus
'> tap equal
'> tap bracketleft
'> tap bracketright
'> tap backslash
'> tap semicolon
'> tap apostrophe
'> tap comma
'> tap period
'> tap slash
'> tap space
'> tap Return
'> tap BackSpace
'> tap Tab
'> tap Delete
'> tap Left
'> tap Home
'> tap F1
'> tap F11
'> tap Alt_L
'> tap Alt_R
'> down Control_L
'> tap Alt_L
'> up Control_L
'> up Shift_L
'> down Shift_R
'> tap q
'> up Shift_R
'> down a
'> down Shift_L
'> up a
'> up Shift_L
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
PRINT "held"; _KEYDOWN(97); _KEYDOWN(65)
SYSTEM
