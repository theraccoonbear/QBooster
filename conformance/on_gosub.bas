' Probes: ON expr GOSUB: selectors 1..n call and RETURN continues after the statement, 0, above n and a negative selector (error 5) call nothing and push nothing, float selectors round to even, repeated labels, a single label, nesting with GOSUB and ON GOTO, inside a SUB, in a loop, and RETURN label out of an ON GOSUB.
$CONSOLE:ONLY
DIM e AS INTEGER, i AS INTEGER, s AS SINGLE, hits AS INTEGER
ON ERROR GOTO Trap

FOR i = -1 TO 4
    e = 0
    PRINT "i ="; i
    ON i GOSUB one, two, three
    PRINT "  back, e ="; e
NEXT

PRINT "float selectors"
FOR s = .25 TO 3.75 STEP .5
    PRINT s;
    ON s GOSUB one, two, three
    PRINT "  back"
NEXT

PRINT "repeated and single labels"
ON 2 GOSUB one, one, three
ON 1 GOSUB two
ON 2 GOSUB two
PRINT "  done"

PRINT "nesting"
ON 2 GOSUB nest1, nest2
PRINT "  back from nesting"

PRINT "stack stays balanced after a failed selector"
ON -3 GOSUB one
ON 9 GOSUB one
RETURN
PRINT "  e ="; e

PRINT "in a sub"
InSub 1
InSub 2
InSub 0

PRINT "as the body of IF"
i = 3
IF i = 3 THEN ON i GOSUB one, two, three
PRINT "  back"

PRINT "RETURN label out of an ON GOSUB"
ON 1 GOSUB leave
PRINT "  not reached"
lft:
PRINT "  left, then balanced"
e = 0
RETURN
PRINT "  e ="; e
SYSTEM

one: PRINT "  one": RETURN
two: PRINT "  two": RETURN
three: PRINT "  three": RETURN

nest1:
PRINT "  nest1"
ON 2 GOSUB nest2, three
PRINT "  nest1 end"
RETURN

nest2:
PRINT "  nest2"
ON 1 GOSUB two
PRINT "  nest2 end"
RETURN

leave:
PRINT "  leave"
RETURN lft

Trap:
e = ERR
PRINT " trap"; ERR
RESUME NEXT

SUB InSub (n AS INTEGER)
    ON n GOSUB s1, s2
    PRINT "  sub back"
    EXIT SUB
    s1: PRINT "  sub one": RETURN
    s2: PRINT "  sub two": RETURN
END SUB
