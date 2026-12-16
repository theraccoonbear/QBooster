' _KEYCLEAR 1 empties the INKEY$ buffer, 2 the _KEYHIT buffer, 3 neither of them, no argument both; held keys stay held; INKEY$ keeps 15 characters and drops later ones, _KEYHIT keeps them all; input injected (docs/adr/1055-*.md) with a handshake per step, each step ending on a held key
' window
'> wait ready
'> tap a
'> tap b
'> down Shift_L
'> wait s1
'> up Shift_L
'> tap c
'> down Control_L
'> wait s2
'> up Control_L
'> tap d
'> down Alt_L
'> wait s3
'> up Alt_L
'> tap e
'> down Shift_R
'> wait s4
'> up Shift_R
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
'> down Shift_L
'> wait s5
'> up Shift_L
$CONSOLE
DIM SHARED s AS STRING, timedout AS LONG
DIM n AS LONG
SCREEN _NEWIMAGE(64, 48, 32)
DO WHILE _MOUSEX = -1 AND n < 500: _DELAY 0.01: n = n + 1: LOOP
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
WaitHeld 100304
_KEYCLEAR 1
Drain "s1"
WaitHeld 100306
_KEYCLEAR 2
Drain "s2"
WaitHeld 100308
_KEYCLEAR 3
Drain "s3"
WaitHeld 100303
_KEYCLEAR
s = s + "held" + STR$(_KEYDOWN(100303)) + CHR$(10)
Drain "s4"
WaitHeld 100304
Drain "s5"
_DEST _CONSOLE
PRINT "complete"; timedout = 0
PRINT s
SYSTEM

SUB WaitHeld (code AS LONG)
    DIM n AS LONG
    DO WHILE _KEYDOWN(code) = 0 AND n <= 1000: _DELAY 0.01: n = n + 1: LOOP
    IF n > 1000 THEN timedout = timedout + 1
END SUB

' Appends what INKEY$ and then _KEYHIT hold, then creates the handshake file.
SUB Drain (f AS STRING)
    DIM k AS STRING, h AS LONG
    s = s + "inkey"
    DO
        k = INKEY$
        IF LEN(k) THEN s = s + STR$(ASC(k))
    LOOP WHILE LEN(k)
    s = s + CHR$(10) + "keyhit"
    DO
        h = _KEYHIT
        IF h THEN s = s + STR$(h)
    LOOP WHILE h
    s = s + CHR$(10)
    OPEN f FOR OUTPUT AS #1: CLOSE #1
END SUB
