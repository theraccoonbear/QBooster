' Includes relative to the including file with case preserved, nested includes, conditional metacommands, LET and CHECKING metacommands
$CONSOLE:ONLY
'$INCLUDE:'include/Inc_Mixed.bi'
PRINT "main after first include"; incA
REM $INCLUDE: 'include/inc_rem.bi'
$LET RB = 1
$LET OTHER = abc
$IF WIN THEN
    PRINT "win"
$ELSE
    PRINT "not win"
$END IF
$IF LINUX THEN
    PRINT "linux"
$END IF
$IF RB = 1 THEN
    PRINT "rb is 1"
$ELSE
    PRINT "rb is not 1"
$END IF
$IF RELEASEBUILD = 1 THEN
    PRINT "release"
$ELSE
    PRINT "not release"
$END IF
$IF OTHER = ABC THEN
    PRINT "other is abc"
$END IF
$IF RB = 2 THEN
    PRINT "rb 2"
$ELSEIF RB = 1 THEN
    PRINT "elseif rb 1"
$ELSE
    PRINT "else"
$END IF
$IF WIN THEN
    $IF RB = 1 THEN
        PRINT "nested win"
    $END IF
$ELSE
    $IF RB = 1 THEN
        PRINT "nested not win rb"
    $ELSE
        PRINT "nested not win not rb"
    $END IF
$END IF
$IF 64BIT THEN
    PRINT "64bit"
$END IF
$IF 32BIT THEN
    PRINT "32bit"
$END IF
$CHECKING:OFF
PRINT "checking off"
$CHECKING:ON
PRINT "end"
SYSTEM
