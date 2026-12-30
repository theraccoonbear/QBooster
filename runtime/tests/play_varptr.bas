' PLAY's X and = (and DRAW's, which read the same names) where qbooster differs from qb64pe on purpose (docs/adr/1339-*.md), so no case can be blessed; run by scripts/headless-output-test.sh
$CONSOLE:ONLY
DIM SHARED e AS LONG
DIM a AS STRING, r AS STRING, n AS INTEGER, lp AS STRING, bad AS STRING, l1 AS STRING, l2 AS STRING
DIM SHARED ks AS STRING, kn AS STRING, kf AS STRING
DIM b7 AS _BIT * 7, u7 AS _UNSIGNED _BIT * 7, b40 AS _BIT * 40, u40 AS _UNSIGNED _BIT * 40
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
lp = "C X" + VARPTR$(lp)
PLAY "T32 L1 X" + VARPTR$(lp)
Show "a string of a note that names itself"
PRINT "nothing to hear:"; PLAY(0) = 0
PLAY "T255 L64 D"
Show "the PLAY after it"
PRINT "one short note to hear:"; PLAY(0) < .1
l1 = "C X" + VARPTR$(l2)
l2 = "D X" + VARPTR$(l1) + " E"
PLAY l1
Show "two strings that name each other"
_DELAY .1
bad = "Z"
PLAY "X" + VARPTR$(bad) + "O9"
Show "an error in the string"
PLAY "O4"
Show "the PLAY after it"
a = ""
PLAY "X" + VARPTR$(a)
Show "an emptied string"
PRINT "nothing to hear:"; PLAY(0) = 0
n = 4
PLAY "X" + CHR$(3) + RIGHT$(VARPTR$(n), 2)
Show "X, a number named as a string"
PLAY "O=" + CHR$(20) + RIGHT$(VARPTR$(n), 2)
Show "=, an INTEGER named as a LONG"
PLAY "O=" + CHR$(2) + RIGHT$(VARPTR$(bad), 2)
Show "=, a string named as an INTEGER"
Keep
PLAY "X" + ks
Show "X of a string of a SUB that has returned"
PLAY "O=" + kn
Show "= of a number of a SUB that has returned"
PLAY "X" + kf
Show "X of a fixed-length string of a SUB that has returned"
REDIM dyn(3) AS STRING
dyn(2) = "O3"
r = VARPTR$(dyn(2))
PLAY "X" + r
Show "X of an element"
ERASE dyn
PLAY "X" + r
Show "X of an element after ERASE"
b7 = 5: u7 = 4: b40 = 3: u40 = 200
PLAY "O=" + VARPTR$(b7) + " O=" + VARPTR$(u7) + " O=" + VARPTR$(b40)
Show "_BITs set one after another"
PRINT "they keep their values:"; b7; u7; b40; u40
PLAY "O=" + VARPTR$(u40)
Show "the last of them"
_DEST _NEWIMAGE(32, 16, 32)
n = 4
DRAW "X" + CHR$(3) + RIGHT$(VARPTR$(n), 2)
_DEST _CONSOLE
Show "DRAW X, a number named as a string"
_DEST _NEWIMAGE(32, 16, 32)
DRAW "R=" + CHR$(20) + RIGHT$(VARPTR$(n), 2)
_DEST _CONSOLE
Show "DRAW =, an INTEGER named as a LONG"
_DEST _NEWIMAGE(32, 16, 32)
DRAW "X" + ks
_DEST _CONSOLE
Show "DRAW X of a string of a SUB that has returned"
_DEST _NEWIMAGE(200, 16, 32)
a = "S50"
DRAW "X" + VARPTR$(a)
a = "S1"
DRAW "X" + VARPTR$(a) + " R8"
n = POINT(0) - 100
_DEST _CONSOLE
Show "DRAW X of S50, then of S1 in the same string"
PRINT "R8 at scale 1, where qb64pe reads S10 and moves by 20:"; n
SYSTEM
handler:
e = ERR
RESUME NEXT
SUB Show (t AS STRING)
    PRINT t; ":"; e
    e = 0
END SUB
SUB Keep
    DIM s AS STRING, i AS INTEGER, f AS STRING * 2
    s = "O3" + SPACE$(500): i = 3: f = "O3"
    ks = VARPTR$(s): kn = VARPTR$(i): kf = VARPTR$(f)
    PLAY "X" + ks + " O=" + kn + " X" + kf
    Show "in the SUB"
END SUB
