' Alt with Return steps full screen through _STRETCH, _STRETCH _SMOOTH, _SQUAREPIXELS and _SQUAREPIXELS _SMOOTH instead of reporting the press of Return: neither _KEYHIT nor INKEY$ gets it, its release and the alt key are reported; input injected (docs/adr/1055-*.md) with a handshake per step. A fifth step (off) is left out: whether _FULLSCREEN then reads 0 depends on whether the window has gone full screen yet (libqb keydown, ALT+ENTER)
' window
'> wait ready
'> down Alt_L
'> tap Return
'> up Alt_L
'> tap a
'> wait s1
'> down Alt_L
'> tap Return
'> up Alt_L
'> tap a
'> wait s2
'> down Alt_L
'> tap Return
'> up Alt_L
'> tap a
'> wait s3
'> down Alt_L
'> tap Return
'> up Alt_L
'> tap a
'> wait s4
$CONSOLE
DIM SHARED s AS STRING, timedout AS LONG
DIM n AS LONG
SCREEN _NEWIMAGE(64, 48, 32)
DO WHILE _MOUSEX = -1 AND n < 500: _DELAY 0.01: n = n + 1: LOOP
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
s = "start" + STR$(_FULLSCREEN) + STR$(_SMOOTH) + CHR$(10)
Stage "s1"
Stage "s2"
Stage "s3"
Stage "s4"
_DEST _CONSOLE
PRINT "complete"; timedout = 0
PRINT s
SYSTEM

' Reads _KEYHIT until the release of a, then INKEY$, appends them with _FULLSCREEN and _SMOOTH and creates the handshake file.
SUB Stage (f AS STRING)
    DIM k AS LONG, n AS LONG, t AS STRING
    DO
        k = _KEYHIT
        IF k THEN s = s + STR$(k) ELSE _DELAY 0.01: n = n + 1
    LOOP UNTIL k = -97 OR n > 1000
    IF n > 1000 THEN timedout = timedout + 1
    DO
        t = INKEY$
        IF LEN(t) THEN s = s + " inkey" + STR$(ASC(t))
    LOOP WHILE LEN(t)
    s = s + " full" + STR$(_FULLSCREEN) + STR$(_SMOOTH) + CHR$(10)
    OPEN f FOR OUTPUT AS #1: CLOSE #1
END SUB
