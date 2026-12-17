' SLEEP in a window ends on a key press: with no argument, 0 and a negative count (no time limit) and with a count (SLEEP 5 ends well before 5 s); a key pressed before the SLEEP began, and its release during it, do not end SLEEP 1 (it lasts about 1 s); timed with TIMER(.001), booleans with wide margins; input injected (docs/adr/1055-*.md) with a handshake per step
' window
$CONSOLE
DIM SHARED s AS STRING
DIM t AS DOUBLE, d1 AS DOUBLE, d2 AS DOUBLE, n AS LONG
'> wait s1
'> tap a
'> wait s2
'> tap b
'> wait s3
'> tap c
'> wait s4
'> tap d
'> wait s5
'> down e
'> wait s6
'> up e
'> wait s7
'> tap Escape
SCREEN _NEWIMAGE(64, 48, 32)
DO WHILE _MOUSEX = -1 AND n < 500: _DELAY 0.01: n = n + 1: LOOP
Ready "s1"
SLEEP
Drain -97
Ready "s2"
SLEEP 0
Drain -98
Ready "s3"
SLEEP -1
Drain -99
t = TIMER(.001)
Ready "s4"
SLEEP 5
d1 = TIMER(.001) - t
IF d1 < 0 THEN d1 = d1 + 86400
Drain -100
Ready "s5"
Drain 101
t = TIMER(.001)
Ready "s6"
SLEEP 1
d2 = TIMER(.001) - t
IF d2 < 0 THEN d2 = d2 + 86400
Drain -101
Ready "s7"
Drain -27
_DEST _CONSOLE
PRINT s
PRINT "SLEEP 5 ended early"; d1 < 3
PRINT "SLEEP 1 across a release"; d2 >= .9; d2 < 3
SYSTEM

SUB Ready (f AS STRING)
    OPEN f FOR OUTPUT AS #1: CLOSE #1
END SUB

' Reads _KEYHIT into s until target arrives (or about 10 s pass).
SUB Drain (target AS LONG)
    DIM k AS LONG, n AS LONG
    DO
        k = _KEYHIT
        IF k THEN
            s = s + STR$(k)
        ELSE
            _DELAY 0.01
            n = n + 1
        END IF
    LOOP UNTIL k = target OR n > 1000
    IF n > 1000 THEN s = s + " timeout"
END SUB
