' host handshake: with the default poll budget (one host frame) poll points right after a yield do not yield
$CONSOLE:ONLY
PRINT "a"
FOR i% = 1 TO 10
    t# = TIMER
    k& = _KEYHIT
NEXT
PRINT "b"
_DELAY 0.015625
FOR i% = 1 TO 10
    t# = TIMER
    k& = _KEYHIT
NEXT
PRINT "c"
SYSTEM
