' SPC(n) in PRINT and as a string on the console: n spaces MOD 80, none below 0; error 6 outside -32768 to 32767
$CONSOLE:ONLY
DIM s AS STRING, d AS SINGLE
ON ERROR GOTO h
PRINT SPC(3); 1
PRINT "ab"; SPC(2); "cd"; SPC(0); "ef"
PRINT SPC(4)
PRINT "|"; SPC(2),
PRINT "|"
PRINT SPC(-1); "|"; SPC(-32768); "|"
PRINT SPC(79); "|"
PRINT SPC(80); "|"; SPC(81); "|"; SPC(165); "|"; SPC(32767); "|"
d = 2.5: PRINT SPC(d); "|"
d = 3.5: PRINT SPC(d); "|"
s = SPC(6)
PRINT LEN(s); "["; s; "]"
PRINT "<" + SPC(3) + ">"
PRINT LEN(SPC(100)); LEN(SPC(80)); LEN(SPC(-5))
PRINT "before"; SPC(32768); "after"
PRINT "next"
PRINT LEN(SPC(-32769))
SYSTEM
h:
PRINT "error"; ERR; "line"; _ERRORLINE
RESUME NEXT
