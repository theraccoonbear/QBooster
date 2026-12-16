' host handshake: an unhandled error in a SUB finishes the program with status 1
' host: --budget 0
$CONSOLE:ONLY
PRINT "x"
Fail
PRINT "not reached"

SUB Fail
    _DISPLAY
    ERROR 5
END SUB
