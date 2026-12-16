' host handshake: with qbooster --watchdog a loop that reads nothing still returns to the host, which can stop it
' qbooster: --watchdog
' host: --budget 0 --stop-after 2
$CONSOLE:ONLY
PRINT "start"
DO
    i& = i& + 1
LOOP
