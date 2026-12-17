' $ELSE IF, spelled with one or more blanks or as $ELSEIF: the first true branch is taken, a later condition is not evaluated, and in an inactive region none is taken
$CONSOLE:ONLY
$LET N = 3
$IF N = 1 THEN
    PRINT "one"
$ELSE IF N = 2 THEN
    PRINT "two"
$ELSE IF N = 3 THEN
    PRINT "three"
$ELSE IF N > 2 THEN
    PRINT "more than two"
$ELSE
    PRINT "else"
$END IF
$IF N = 1 THEN
    PRINT "spaced: one"
$ELSE   IF N = 3 THEN
    PRINT "spaced: three"
$END IF
$IF N = 1 THEN
    PRINT "mixed: one"
$ELSEIF N = 2 THEN
    PRINT "mixed: two"
$ELSE IF N = 4 THEN
    PRINT "mixed: four"
$ELSE
    PRINT "mixed: else"
$END IF
$IF N = 3 THEN
    PRINT "taken: if"
$ELSE IF A B C THEN
    PRINT "taken: else if"
$END IF
$if n = 9 then
    PRINT "lower: if"
$else if n = 3 then
    PRINT "lower: else if"
$end if
$IF WIN THEN
    $IF N = 1 THEN
        PRINT "inactive: one"
    $ELSE IF N = 3 THEN
        PRINT "inactive: three"
    $ELSE
        PRINT "inactive: else"
    $END IF
$ELSE IF LINUX THEN
    PRINT "outer else if"
$END IF
SYSTEM
