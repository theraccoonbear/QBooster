' PLAY's X and = where qbooster differs from qb64pe on purpose (docs/adr/1339-*.md), so no case can be blessed; run by scripts/headless-output-test.sh
$CONSOLE:ONLY
DIM SHARED e AS LONG
DIM a AS STRING, r AS STRING, n AS INTEGER, lp AS STRING, bad AS STRING
ON ERROR GOTO handler
PLAY "MB T255 L64"
a = "L1 C C C C"
r = VARPTR$(a) ' the only name given so far, so its neighbour names nothing
r = CHR$(ASC(r, 2) XOR 1) + MID$(r, 3)
PLAY "X" + CHR$(3) + r
Show "X, a name of nothing"
PLAY "O=" + CHR$(2) + r
Show "=, a name of nothing"
n = 0
PLAY "X" + VARPTR$(n)
Show "X of a number"
lp = "X" + VARPTR$(lp)
PLAY "X" + VARPTR$(lp)
Show "a string that names itself"
bad = "Z"
PLAY "X" + VARPTR$(bad) + "O9"
Show "an error in the string"
PLAY "O4"
Show "the PLAY after it"
a = ""
PLAY "X" + VARPTR$(a)
Show "an emptied string"
PRINT "nothing to hear:"; PLAY(0) = 0
SYSTEM
handler:
e = ERR
RESUME NEXT
SUB Show (t AS STRING)
    PRINT t; ":"; e
    e = 0
END SUB
