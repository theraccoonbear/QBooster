' $IF _CONSOLE_ is 0 in a program without $CONSOLE; results through /dev/stdout
' window
$SCREENHIDE
DIM f AS INTEGER
f = FREEFILE
OPEN "/dev/stdout" FOR APPEND AS #f
$IF _CONSOLE_ = 0 THEN
    PRINT #f, "_CONSOLE_ = 0"
$ELSE
    PRINT #f, "_CONSOLE_ <> 0"
$END IF
$IF _CONSOLE_ THEN
    PRINT #f, "_CONSOLE_ true"
$ELSE
    PRINT #f, "_CONSOLE_ false"
$END IF
$IF _CONSOLE_ = DEFINED THEN
    PRINT #f, "_CONSOLE_ defined"
$END IF
CLOSE #f
SYSTEM
