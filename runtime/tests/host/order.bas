' host handshake: each yield kind reaches the host in program order (poll budget 0)
' host: --budget 0
$CONSOLE:ONLY
PRINT "a"
_DISPLAY
PRINT "b"
_DELAY 0.25
PRINT "c"
t# = TIMER
PRINT "d"
k& = _KEYHIT
PRINT "e"
d& = _DEVICES
PRINT "f"
r# = _SNDRAWLEN
PRINT "g"
SYSTEM 3
