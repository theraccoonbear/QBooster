' Bare RESUME (retry) after the handler fixes the subscript: assignments, PRINT, statements sharing a line, a SUB argument, FOR start/limit/step, statements in a SUB, a FUNCTION and a GOSUB (nested), a handler that needs two tries, RETURN label on an empty stack (handled at the label, so RESUME goes on after it) and RESUME outside a handler
$CONSOLE:ONLY
DIM SHARED a(1 TO 4) AS INTEGER
DIM SHARED i AS INTEGER, tries AS INTEGER, need AS INTEGER
DIM n AS INTEGER, x AS INTEGER, k AS INTEGER
ON ERROR GOTO handler
a(1) = 10: a(2) = 20: a(3) = 30: need = 1

PRINT "-- assignment"
i = 7
x = a(i) + 1
PRINT x

PRINT "-- PRINT runs again from its start"
i = 7
PRINT "p"; a(i); "q"

PRINT "-- statements on one line"
i = 7: n = 0
n = n + 1: x = a(i): n = n + 10
PRINT n; x

PRINT "-- SUB argument"
i = 7
show a(i)

PRINT "-- FOR start"
i = 7
FOR k = a(i) TO 21: PRINT k;: NEXT: PRINT

PRINT "-- FOR limit"
i = 7
FOR k = 18 TO a(i): PRINT k;: NEXT: PRINT

PRINT "-- FOR step"
i = 7: n = 0
FOR k = 1 TO 100 STEP a(i): n = n + 1: NEXT
PRINT n; k

PRINT "-- inside a SUB"
i = 7
inner
PRINT "after inner"

PRINT "-- inside a FUNCTION"
i = 7
PRINT twice + 1

PRINT "-- inside a GOSUB"
i = 7
GOSUB sub1
PRINT "after sub1"

PRINT "-- nested GOSUB"
i = 7
GOSUB sub2
PRINT "after sub2"

PRINT "-- two tries"
i = 7: need = 2
x = a(i)
PRINT x
need = 1

PRINT "-- RETURN label on an empty stack"
RETURN retlbl
PRINT "skipped"
retlbl:
PRINT "at retlbl"

PRINT "-- RESUME outside a handler"
RESUME
PRINT "after RESUME"
PRINT "done"
SYSTEM

handler:
tries = tries + 1
PRINT "error"; ERR; "at line"; _ERRORLINE; "try"; tries
IF ERR = 20 THEN tries = 0: RESUME NEXT
IF tries >= need THEN i = 2: tries = 0
RESUME

sub1:
PRINT "sub1"; a(i)
RETURN

sub2:
PRINT "sub2 in"
i = 7
GOSUB sub1
PRINT "sub2 out"; a(i + 1)
RETURN

SUB show (v AS INTEGER)
PRINT "show"; v
END SUB

SUB inner
PRINT "inner a"
PRINT "inner b"; a(i)
END SUB

FUNCTION twice
twice = a(i) * 2
END FUNCTION
