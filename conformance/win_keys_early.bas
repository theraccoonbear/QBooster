' Keys pressed while the program does not poll (a busy wait on TIMER, _DELAY) wait in the buffers: INKEY$ then returns them (15 at most, later ones dropped) and _KEYHIT every press and release in order; a held key is held when polling starts; input injected (docs/adr/1055-*.md) with a handshake per phase
' window
' realtime-input
$CONSOLE
'> wait w1
'> tap a
'> tap b
'> tap c
'> down Shift_L
'> wait w2
'> up Shift_L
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
'> wait w3
'> tap z
'> wait w4
'> tap x
'> wait w5
'> tap y
DIM SHARED s AS STRING, timedout AS LONG
DIM t AS DOUBLE, d AS DOUBLE, n AS LONG
SCREEN _NEWIMAGE(64, 48, 32)
LINE (0, 0)-(63, 47), _RGB32(200, 0, 0), BF
DO WHILE _MOUSEX = -1 AND n < 500: _DELAY 0.01: n = n + 1: LOOP
' phase 1: a busy wait, three taps and Shift held
Ready "w1"
t = TIMER(.001)
DO WHILE TIMER(.001) - t < 1: LOOP
s = s + "held" + STR$(_KEYDOWN(100304)) + CHR$(10)
Drain
' phase 2: _DELAY, twenty taps
Ready "w2"
_DELAY 1
Drain
' phase 3: _DELAY again, one tap
Ready "w3"
_DELAY 1
Drain
' phase 4: a tap during a busy wait, then SLEEP 1: a key pressed before the SLEEP began does not end it
Ready "w4"
t = TIMER(.001)
DO WHILE TIMER(.001) - t < .5: LOOP
t = TIMER(.001)
SLEEP 1
d = TIMER(.001) - t
IF d < 0 THEN d = d + 86400
s = s + "sleep" + STR$(d >= .9) + STR$(d < 3) + CHR$(10)
Drain
' phase 5: the program polls first, then waits for the tap
Ready "w5"
n = 0
DO WHILE LEN(INKEY$) = 0 AND n <= 1000: _DELAY 0.01: n = n + 1: LOOP
s = s + "polled" + STR$(n <= 1000) + CHR$(10)
_DEST _CONSOLE
PRINT "complete"; timedout = 0
PRINT s
SYSTEM

SUB Ready (f AS STRING)
    OPEN f FOR OUTPUT AS #1: CLOSE #1
END SUB

' Appends what INKEY$ and then _KEYHIT hold.
SUB Drain
    DIM k AS STRING, h AS LONG, n AS LONG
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
END SUB
