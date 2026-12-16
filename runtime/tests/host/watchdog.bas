' host handshake: with qbooster --watchdog, FOR, WHILE, DO and a backward GOTO yield after 1025 back-edges
' qbooster: --watchdog
' host: --budget 0
$CONSOLE:ONLY
PRINT "for"
FOR i& = 1 TO 1026
NEXT
PRINT "while"
WHILE j& < 1025
    j& = j& + 1
WEND
PRINT "do"
DO
    k& = k& + 1
LOOP UNTIL k& = 1026
PRINT "goto"
again:
m& = m& + 1
IF m& < 1026 THEN GOTO again
PRINT "end"
SYSTEM
