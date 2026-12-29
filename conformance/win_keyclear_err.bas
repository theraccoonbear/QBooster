' _KEYCLEAR empties no buffer when its operand has raised an error (a subscript out of range); input injected (docs/adr/1055-*.md)
' window
'> wait ready
'> tap a
'> tap b
'> down Shift_L
'> wait done
'> up Shift_L
$CONSOLE
DIM e(9) AS LONG, n AS LONG, h AS LONG, k AS STRING, s AS STRING
ON ERROR GOTO fail
SCREEN _NEWIMAGE(64, 48, 32)
DO WHILE _MOUSEX = -1 AND n < 500: _DELAY 0.01: n = n + 1: LOOP
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
n = 0
DO WHILE _KEYDOWN(100304) = 0 AND n <= 1000: _DELAY 0.01: n = n + 1: LOOP
IF n > 1000 THEN s = "timed out" + CHR$(10)
_KEYCLEAR e(99) + 1
s = s + "inkey"
DO
    k = INKEY$
    IF LEN(k) THEN s = s + STR$(ASC(k))
LOOP WHILE LEN(k)
_KEYCLEAR e(99) + 2
s = s + CHR$(10) + "keyhit"
DO
    h = _KEYHIT
    IF h THEN s = s + STR$(h)
LOOP WHILE h
OPEN "done" FOR OUTPUT AS #1: CLOSE #1
_DEST _CONSOLE
PRINT s
SYSTEM
fail: s = s + "error" + STR$(ERR) + CHR$(10): RESUME NEXT
