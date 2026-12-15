' GOTO and labels, single-line IF forms, ELSEIF, ':' separators and '_' line continuation
$CONSOLE:ONLY
DIM i AS INTEGER, s AS STRING
i = 0
again:
i = i + 1
IF i < 3 THEN GOTO again
PRINT "i ="; i
GOTO skip
PRINT "skipped"
skip:
PRINT "after skip"
IF i = 3 THEN PRINT "a": PRINT "b" ELSE PRINT "c": PRINT "d"
IF i = 4 THEN PRINT "a": PRINT "b" ELSE PRINT "c": PRINT "d"
IF i = 3 THEN i = 10 ELSE i = 20
PRINT i
IF i THEN PRINT "truthy"
IF i = 0 THEN PRINT "zero" ELSE IF i = 10 THEN PRINT "ten" ELSE PRINT "other"
FOR i = 1 TO 4
    IF i = 1 THEN
        PRINT "one"
    ELSEIF i = 2 THEN
        PRINT "two"
    ELSEIF i = 3 THEN PRINT "three (same line)"
    ELSE
        PRINT "else"; i
    END IF
NEXT
IF i > 0 THEN ' a comment after THEN keeps a block IF
    PRINT "block with comment"
END IF
s = "con" + _
    "tinued" + _
    "!"
PRINT s
PRINT 1 + _
      2
i = 0: i = i + 1: i = i * 5: PRINT i: PRINT "colons"
IF i = 5 THEN GOTO five ELSE GOTO notfive
five: PRINT "five"
GOTO done
notfive: PRINT "not five"
done:
PRINT "done"
SYSTEM
