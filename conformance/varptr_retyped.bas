' The name VARPTR$ gives a number, used as the name of a string: X of it in PLAY and in DRAW is error 5. The LONG is set so that qb64pe, which takes it for a string's length and place, reads the LONG's own four bytes, which are no command
$CONSOLE:ONLY
DIM n AS _UNSIGNED LONG, k AS STRING, e AS LONG
ON ERROR GOTO handler
k = RIGHT$(VARPTR$(n), 2)
n = 4 + 65536 * (ASC(k, 1) + 256 * ASC(k, 2))
PLAY "MB X" + CHR$(3) + k
PRINT "PLAY:"; e
e = 0
_DEST _NEWIMAGE(32, 16, 32)
DRAW "X" + CHR$(3) + k
_DEST _CONSOLE
PRINT "DRAW:"; e
SYSTEM
handler:
e = ERR
RESUME NEXT
