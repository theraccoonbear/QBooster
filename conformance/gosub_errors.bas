' Probes: GOSUB/RETURN with runtime errors: RETURN without GOSUB (error 3) at module level and in a SUB, a RETURN in a SUB that does not match the caller's open GOSUB, an error raised inside a GOSUB block that a handler resumes, a GOSUB inside the handler, and the stack left balanced afterwards.
$CONSOLE:ONLY
DIM e AS INTEGER, hits AS INTEGER

ON ERROR GOTO Trap

PRINT "return without gosub"
e = 0
RETURN
PRINT "  after return, e ="; e

PRINT "return in a sub without gosub"
e = 0
LoneReturn
PRINT "  e ="; e

PRINT "error inside a gosub block"
e = 0
GOSUB risky
PRINT "  back, e ="; e

PRINT "return to the wrong function"
e = 0
GOSUB callsub
PRINT "  back, e ="; e
cont2:
PRINT "gosub inside the handler"
e = 0
ERROR 5
PRINT "  after handler, e ="; e; "hits ="; hits

PRINT "balanced"
e = 0
RETURN
PRINT "  e ="; e
SYSTEM

risky:
PRINT "  risky start"
ERROR 9
PRINT "  risky end"
RETURN

callsub:
PRINT "  callsub"
WrongReturn
PRINT "  callsub end"
RETURN
GOTO cont2

Trap:
e = ERR
PRINT "  trap"; ERR
IF ERR = 5 THEN GOSUB count
RESUME NEXT

count:
hits = hits + 1
PRINT "  count"; hits
RETURN

SUB LoneReturn
    RETURN
    PRINT "  sub after return"
END SUB

SUB WrongReturn
    PRINT "  WrongReturn"
    RETURN
    PRINT "  WrongReturn after"
END SUB
