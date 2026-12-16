' _KEYHIT press and release codes of the keys SSS reads, no modifier held: letters, digits, punctuation, space, Return, BackSpace, Tab, Delete, the arrows, Home, End, PgUp, PgDn, F1-F12, the shift, control and alt keys; input injected (docs/adr/1055-*.md), read until the release of Escape
' window
$CONSOLE
DIM k AS LONG, n AS LONG, c AS LONG, s AS STRING
'> wait ready
'> tap a
'> tap b
'> tap c
'> tap d
'> tap e
'> tap f
'> tap g
'> tap h
'> tap i
'> tap j
'> tap k
'> tap l
'> tap m
'> tap n
'> tap o
'> tap p
'> tap q
'> tap r
'> tap s
'> tap t
'> tap u
'> tap v
'> tap w
'> tap x
'> tap y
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
'> tap Right
'> tap Up
'> tap Down
'> tap Home
'> tap End
'> tap Prior
'> tap Next
'> tap F1
'> tap F2
'> tap F3
'> tap F4
'> tap F5
'> tap F6
'> tap F7
'> tap F8
'> tap F9
'> tap F10
'> tap F11
'> tap F12
'> tap Shift_L
'> tap Shift_R
'> tap Control_L
'> tap Control_R
'> tap Alt_L
'> tap Alt_R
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
