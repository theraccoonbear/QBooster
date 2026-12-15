' Error 5 from _MEMNEW(-1) is trapped by ON ERROR; the memory errors 300 to 315 are not, and end the program
' fatal: Memory region out of range
$CONSOLE:ONLY
DIM m AS _MEM, l AS LONG
ON ERROR GOTO h
m = _MEMNEW(-1)
PRINT "after new"; m.SIZE; m.TYPE; _MEMEXISTS(m)
m = _MEMNEW(8)
l = _MEMGET(m, m.OFFSET + 8, LONG)
PRINT "not reached"
SYSTEM

h:
PRINT "handler"; ERR
RESUME NEXT
