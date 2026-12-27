' _TITLE whose argument raises an error does nothing: the title set before stays, as does "" before any _TITLE
$CONSOLE:ONLY
DIM SHARED er AS LONG
DIM a(3) AS STRING, k AS LONG
ON ERROR GOTO oops
a(1) = "one"
k = 99
er = 0: _TITLE a(k): PRINT "none yet"; er; "["; _TITLE$; "]"
_TITLE "kept"
er = 0: _TITLE a(k): PRINT "array"; er; "["; _TITLE$; "]"
er = 0: _TITLE "x" + CHR$(k * 10): PRINT "chr"; er; "["; _TITLE$; "]"
er = 0: _TITLE a(k) + "tail": PRINT "sum"; er; "["; _TITLE$; "]"
er = 0: _TITLE a(1): PRINT "good"; er; "["; _TITLE$; "]"
SYSTEM
oops:
er = ERR
RESUME NEXT
