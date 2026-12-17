' $IF with AND, OR and XOR mixed: left to right without precedence, comparisons first, then a $ELSEIF and a nested $IF with them
$CONSOLE:ONLY
$LET A = 1
$LET B = 2
$IF 0 AND 0 OR 1 THEN
    PRINT "0 AND 0 OR 1 yes"
$ELSE
    PRINT "0 AND 0 OR 1 no"
$END IF
$IF 1 OR 0 AND 0 THEN
    PRINT "1 OR 0 AND 0 yes"
$ELSE
    PRINT "1 OR 0 AND 0 no"
$END IF
$IF 1 OR 1 XOR 1 THEN
    PRINT "1 OR 1 XOR 1 yes"
$ELSE
    PRINT "1 OR 1 XOR 1 no"
$END IF
$IF 1 XOR 1 OR 1 THEN
    PRINT "1 XOR 1 OR 1 yes"
$ELSE
    PRINT "1 XOR 1 OR 1 no"
$END IF
$IF WIN AND LINUX OR MAC THEN
    PRINT "WIN AND LINUX OR MAC yes"
$ELSE
    PRINT "WIN AND LINUX OR MAC no"
$END IF
$IF WIN OR LINUX AND A THEN
    PRINT "WIN OR LINUX AND A yes"
$ELSE
    PRINT "WIN OR LINUX AND A no"
$END IF
$IF A = 1 AND B = 2 OR WIN THEN
    PRINT "A = 1 AND B = 2 OR WIN yes"
$ELSE
    PRINT "A = 1 AND B = 2 OR WIN no"
$END IF
$IF A = 2 OR B > 1 AND VERSION >= 4.5 XOR MAC THEN
    PRINT "A = 2 OR B > 1 AND VERSION >= 4.5 XOR MAC yes"
$ELSE
    PRINT "A = 2 OR B > 1 AND VERSION >= 4.5 XOR MAC no"
$END IF
$IF WIN AND MAC THEN
    PRINT "elseif: first"
$ELSEIF LINUX AND A = 1 THEN
    PRINT "elseif: second"
$ELSE
    PRINT "elseif: else"
$END IF
$IF LINUX OR WIN THEN
    $IF A AND B XOR LINUX THEN
        PRINT "nested: yes"
    $ELSE
        PRINT "nested: no"
    $END IF
$END IF
SYSTEM
