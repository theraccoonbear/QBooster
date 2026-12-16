' host handshake: yields inside recursion, a GOSUB subroutine and an ON ERROR handler keep their state; SYSTEM from a SUB finishes the program
' host: --budget 0
$CONSOLE:ONLY
ON ERROR GOTO handler
IF Depth%(3) = 6 THEN PRINT "sum ok"
GOSUB sub1
PRINT "back from gosub"
ERROR 5
PRINT "resumed"
Deep 2
PRINT "not reached"
handler:
_DISPLAY
IF ERR = 5 THEN PRINT "handler err 5"
RESUME NEXT
sub1:
PRINT "in gosub"
_DISPLAY
RETURN

FUNCTION Depth% (n%)
    DIM here AS STRING
    here = "level " + CHR$(48 + n%)
    _DISPLAY
    IF n% > 0 THEN r% = Depth%(n% - 1) ELSE r% = 0
    PRINT here
    Depth% = r% + n%
END FUNCTION

SUB Deep (n%)
    _DISPLAY
    IF n% > 0 THEN Deep n% - 1 ELSE SYSTEM 4
END SUB
