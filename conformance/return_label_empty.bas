' Probes: RETURN label on an empty GOSUB stack: with a handler, error 3 is raised and RESUME NEXT continues after the statement.
$CONSOLE:ONLY
DIM e AS INTEGER
ON ERROR GOTO Trap

PRINT "before"
RETURN target
PRINT "after return label"
target:
PRINT "at target, e ="; e
SYSTEM

Trap:
e = ERR
PRINT "trap"; ERR
RESUME NEXT
