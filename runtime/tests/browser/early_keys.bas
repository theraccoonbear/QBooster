' Taps that arrive while the program does not poll all wait: 600 of them, sent to the page before the program reads anything (INKEY$ keeps the first 15 characters, _KEYHIT every press and release, as in qb64pe's window); scripts/web-test.mjs --check earlykeys writes the file "go" when the page has taken them
$CONSOLE
DIM k AS STRING, n AS LONG, h AS LONG, ups AS LONG, downs AS LONG, order AS LONG, t AS DOUBLE
SCREEN _NEWIMAGE(64, 48, 32)
LINE (0, 0)-(63, 47), _RGB32(200, 0, 0), BF
DO WHILE _MOUSEX = -1 AND n < 500: _DELAY 0.01: n = n + 1: LOOP
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
t = TIMER(.001)
DO WHILE TIMER(.001) - t < 60 AND NOT _FILEEXISTS("go"): LOOP
n = 0
DO
    k = INKEY$
    IF LEN(k) THEN n = n + 1
LOOP WHILE LEN(k)
_DEST _CONSOLE
PRINT "inkey"; n
n = 0
DO
    h = _KEYHIT
    IF h > 0 THEN
        downs = downs + 1
        IF n MOD 2 <> 0 THEN order = order + 1
    END IF
    IF h < 0 THEN
        ups = ups + 1
        IF n MOD 2 <> 1 THEN order = order + 1
    END IF
    IF h THEN n = n + 1
LOOP WHILE h
PRINT "keyhit"; n; "presses"; downs; "releases"; ups; "out of order"; order
SYSTEM
