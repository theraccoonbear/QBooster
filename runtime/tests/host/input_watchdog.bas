' host handshake: with poll budget 0 and qbooster --watchdog, a loop polls, then the END prompt yields until its line comes
' qbooster: --watchdog
' host: --budget 0 --pipe --feed 2 y\n
$CONSOLE:ONLY
PRINT "loop"
FOR i& = 1 TO 1026
NEXT
PRINT "x"
END
