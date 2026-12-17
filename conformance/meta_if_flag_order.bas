' $IF _CONSOLE_ above $CONSOLE:ONLY sees 2, as qb64pe compiles again with the flag set; $CONSOLE:ONLY in a comment or an inactive region sets nothing
$IF _CONSOLE_ = 2 THEN
    $LET BEFORE = 2
$ELSEIF _CONSOLE_ = 0 THEN
    $LET BEFORE = 0
$ELSE
    $LET BEFORE = OTHER
$END IF
'$CONSOLE
$IF WIN THEN
    $CONSOLE
$END IF
$CONSOLE:ONLY
$IF BEFORE = 2 THEN
    PRINT "above $CONSOLE:ONLY: _CONSOLE_ = 2"
$ELSEIF BEFORE = 0 THEN
    PRINT "above $CONSOLE:ONLY: _CONSOLE_ = 0"
$ELSE
    PRINT "above $CONSOLE:ONLY: other"
$END IF
$IF _CONSOLE_ = 2 THEN
    PRINT "below $CONSOLE:ONLY: _CONSOLE_ = 2"
$ELSE
    PRINT "below $CONSOLE:ONLY: _CONSOLE_ <> 2"
$END IF
SYSTEM
