' INKEY$ for keys alone and with shift, control, alt and control with alt: letters, digits, punctuation, space, Return, BackSpace, Tab, Escape, the F keys, the arrows, Home, End, PgUp, PgDn, Insert, Delete, control characters, NUL, Caps Lock; one code per character, 0:n for CHR$(0) + CHR$(n); input injected (docs/adr/1055-*.md), read until alt with F12
' window
'> wait ready
'> tap a
'> tap z
'> tap 1
'> tap 0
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
'> tap Escape
'> down Shift_L
'> tap a
'> tap 1
'> tap 2
'> tap 6
'> tap minus
'> tap slash
'> tap space
'> tap Return
'> tap BackSpace
'> tap Tab
'> tap Escape
'> up Shift_L
'> down Control_L
'> tap a
'> tap z
'> tap 1
'> tap 2
'> tap 6
'> tap 8
'> tap minus
'> tap bracketleft
'> tap bracketright
'> tap backslash
'> tap grave
'> tap space
'> tap Return
'> tap BackSpace
'> tap Tab
'> tap Escape
'> down Shift_L
'> tap a
'> up Shift_L
'> up Control_L
'> down Alt_L
'> tap a
'> tap z
'> tap 1
'> tap 0
'> tap minus
'> tap equal
'> tap bracketleft
'> tap grave
'> tap comma
'> tap space
'> tap BackSpace
'> tap Tab
'> tap Escape
'> up Alt_L
'> down Control_L
'> down Alt_L
'> tap a
'> tap 1
'> up Alt_L
'> up Control_L
'> tap F1
'> tap F10
'> tap F11
'> down Shift_L
'> tap F1
'> tap F11
'> tap F12
'> up Shift_L
'> down Control_L
'> tap F1
'> tap F12
'> up Control_L
'> down Alt_L
'> tap F1
'> up Alt_L
'> tap Left
'> tap Up
'> tap Right
'> tap Down
'> tap Home
'> tap End
'> tap Prior
'> tap Next
'> tap Insert
'> tap Insert
'> tap Delete
'> down Shift_L
'> tap Left
'> tap Home
'> tap Insert
'> tap Delete
'> up Shift_L
'> down Control_L
'> tap Left
'> tap Up
'> tap Right
'> tap Down
'> tap Home
'> tap End
'> tap Prior
'> tap Next
'> tap Insert
'> tap Delete
'> up Control_L
'> down Alt_L
'> tap Left
'> tap Up
'> tap Right
'> tap Down
'> tap Home
'> tap End
'> tap Prior
'> tap Next
'> tap Insert
'> tap Delete
'> up Alt_L
'> tap Caps_Lock
'> tap a
'> tap 1
'> down Shift_L
'> tap a
'> up Shift_L
'> tap Caps_Lock
'> tap F12
'> down Alt_L
'> tap F12
'> up Alt_L
$CONSOLE
DIM k AS STRING, n AS LONG, c AS LONG, s AS STRING
SCREEN _NEWIMAGE(64, 48, 32)
DO WHILE _MOUSEX = -1 AND n < 500: _DELAY 0.01: n = n + 1: LOOP
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
n = 0
DO
    k = INKEY$
    IF LEN(k) THEN
        IF LEN(k) = 1 THEN s = s + STR$(ASC(k)) ELSE s = s + STR$(ASC(k)) + ":" + LTRIM$(STR$(ASC(k, 2)))
        c = c + 1
        IF c MOD 10 = 0 THEN s = s + CHR$(10)
    ELSE
        _DELAY 0.01
        n = n + 1
    END IF
LOOP UNTIL k = CHR$(0) + CHR$(140) OR n > 1000
_DEST _CONSOLE
PRINT "complete"; n <= 1000; c
PRINT s
SYSTEM
