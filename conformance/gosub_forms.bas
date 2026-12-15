' Probes: every GOSUB/RETURN form: line-number targets, one-line IF THEN/ELSE GOSUB, GOSUB inside SELECT CASE, DO, WHILE and FOR bodies, a GOSUB target defined before the call, a label sharing its line with a statement, RETURN label to a line number, a SUB-local GOSUB while the module has one open, and a SUB called from inside a GOSUB.
$CONSOLE:ONLY
DIM i AS INTEGER, n AS INTEGER, s AS STRING

PRINT "line numbers"
GOSUB 100
GOSUB 100
GOTO 150
100 PRINT "  at 100"
RETURN
150 PRINT "after 150"

PRINT "one-line IF"
n = 1
IF n = 1 THEN GOSUB bump
IF n = 1 THEN GOSUB bump ELSE GOSUB bumpbig
IF n <> 1 THEN GOSUB bump ELSE GOSUB bumpbig
PRINT "  n ="; n
IF n > 0 THEN PRINT "  pos": GOSUB bump: PRINT "  n ="; n

PRINT "SELECT CASE"
FOR i = 1 TO 3
    SELECT CASE i
        CASE 1
            GOSUB bump
        CASE 2
            GOSUB bumpbig
        CASE ELSE
            GOSUB bump
            GOSUB bumpbig
    END SELECT
    PRINT "  i"; i; "n"; n
NEXT i

PRINT "loops"
i = 0
DO WHILE i < 3
    i = i + 1
    GOSUB bump
LOOP
PRINT "  do n ="; n
WHILE i > 0
    i = i - 1
    GOSUB bumpbig
WEND
PRINT "  while n ="; n
FOR i = 1 TO 2
    GOSUB tell
NEXT

PRINT "label sharing a line"
GOSUB sameline
PRINT "  after shared"

PRINT "RETURN to a line number"
GOSUB retnum
PRINT "  skipped"
200 PRINT "  landed at 200"

PRINT "sub with its own gosub while main has one open"
GOSUB mainopen
PRINT "main continues"

PRINT "sub called from a gosub"
GOSUB callsub
PRINT "end"
SYSTEM

bump:
n = n + 1
RETURN

bumpbig:
n = n + 10
RETURN

tell:
PRINT "  tell"; i
RETURN

sameline: PRINT "  in shared": RETURN

retnum:
PRINT "  in retnum"
RETURN 200

mainopen:
PRINT "  main open"
Inner 3
PRINT "  main open done"
RETURN

callsub:
Inner 2
RETURN

SUB Inner (k AS INTEGER)
    DIM j AS INTEGER
    PRINT "  Inner"; k
    FOR j = 1 TO k
        GOSUB tick
    NEXT j
    EXIT SUB
    tick:
    PRINT "    tick"; j
    RETURN
END SUB
