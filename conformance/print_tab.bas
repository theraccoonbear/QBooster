' TAB(n) in PRINT and as a string on the console: the console cursor stays at column 1, so TAB gives n - 1 spaces, n MOD 80 past 80, none below 1; error 6 outside -32768 to 32767
$CONSOLE:ONLY
DIM s AS STRING, d AS DOUBLE
ON ERROR GOTO h
PRINT TAB(3); 1
PRINT "abcdef"; TAB(3); "x"
PRINT TAB(1); "a"; TAB(5); "b"
PRINT TAB(10)
PRINT "|"; TAB(6),
PRINT "|"
PRINT TAB(0); "|"; TAB(-5); "|"; TAB(-32768); "|"
PRINT TAB(80); "|"
PRINT TAB(81); "|"; TAB(85); "|"; TAB(160); "|"; TAB(161); "|"; TAB(32767); "|"
d = 4.5: PRINT TAB(d); "|"
d = 5.5: PRINT TAB(d); "|"
s = TAB(7)
PRINT LEN(s); "["; s; "]"
PRINT "<" + TAB(4) + ">"
PRINT LEN(TAB(100)); LEN(TAB(81)); LEN(TAB(0))
PRINT "before"; TAB(32768); "after"
PRINT "next"
PRINT LEN(TAB(-32769))
SYSTEM
h:
PRINT "error"; ERR; "line"; _ERRORLINE
RESUME NEXT
