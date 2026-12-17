' $IF _CONSOLE_ is 1 in a $CONSOLE program, above the $CONSOLE line too; results on the console through _DEST _CONSOLE
' window
$IF _CONSOLE_ = 1 THEN
    $LET BEFORE = 1
$ELSE
    $LET BEFORE = 0
$END IF
$CONSOLE
$SCREENHIDE
_DEST _CONSOLE
$IF BEFORE = 1 THEN
    PRINT "above $CONSOLE: _CONSOLE_ = 1"
$ELSE
    PRINT "above $CONSOLE: _CONSOLE_ <> 1"
$END IF
$IF _CONSOLE_ = 1 THEN
    PRINT "_CONSOLE_ = 1"
$ELSE
    PRINT "_CONSOLE_ <> 1"
$END IF
$IF _CONSOLE_ THEN
    PRINT "_CONSOLE_ true"
$END IF
SYSTEM
