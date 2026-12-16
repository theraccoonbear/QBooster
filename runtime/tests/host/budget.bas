' host handshake: poll points within the poll budget of the last yield do not yield, and the budget counts from the end of a wait, not from its yield (a wait longer than the budget is not followed by a poll yield). The budget is 1 s, not the default one host frame: a program thread held off the CPU for a frame would make a correct poll yield (#283)
' host: --budget 1000000000
$CONSOLE:ONLY
PRINT "a"
FOR i% = 1 TO 10
    t# = TIMER
    k& = _KEYHIT
NEXT
PRINT "b"
_DELAY 1.25
FOR i% = 1 TO 10
    t# = TIMER
    k& = _KEYHIT
NEXT
PRINT "c"
SYSTEM
