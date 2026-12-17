' $IF VERSION with each comparison operator, against lower, equal and higher versions and other segment counts
$CONSOLE:ONLY
$IF VERSION THEN
    PRINT "version set"
$END IF
$IF VERSION >= 3.14.1 THEN
    PRINT ">= 3.14.1 yes"
$ELSE
    PRINT ">= 3.14.1 no"
$END IF
$IF VERSION >= 4.5.0 THEN
    PRINT ">= 4.5.0 yes"
$ELSE
    PRINT ">= 4.5.0 no"
$END IF
$IF VERSION >= 4.10.0 THEN
    PRINT ">= 4.10.0 yes"
$ELSE
    PRINT ">= 4.10.0 no"
$END IF
$IF VERSION => 4.5.1 THEN
    PRINT "=> 4.5.1 yes"
$ELSE
    PRINT "=> 4.5.1 no"
$END IF
$IF VERSION > 4.4.99 THEN
    PRINT "> 4.4.99 yes"
$ELSE
    PRINT "> 4.4.99 no"
$END IF
$IF VERSION > 4.5.0 THEN
    PRINT "> 4.5.0 yes"
$ELSE
    PRINT "> 4.5.0 no"
$END IF
$IF VERSION > 4.5 THEN
    PRINT "> 4.5 yes"
$ELSE
    PRINT "> 4.5 no"
$END IF
$IF VERSION < 5 THEN
    PRINT "< 5 yes"
$ELSE
    PRINT "< 5 no"
$END IF
$IF VERSION < 4.5.0 THEN
    PRINT "< 4.5.0 yes"
$ELSE
    PRINT "< 4.5.0 no"
$END IF
$IF VERSION < 4.5.0.1 THEN
    PRINT "< 4.5.0.1 yes"
$ELSE
    PRINT "< 4.5.0.1 no"
$END IF
$IF VERSION <= 4.5.0 THEN
    PRINT "<= 4.5.0 yes"
$ELSE
    PRINT "<= 4.5.0 no"
$END IF
$IF VERSION <= 3.14.1 THEN
    PRINT "<= 3.14.1 yes"
$ELSE
    PRINT "<= 3.14.1 no"
$END IF
$IF VERSION =< 4.6 THEN
    PRINT "=< 4.6 yes"
$ELSE
    PRINT "=< 4.6 no"
$END IF
$IF VERSION = 4.5.0 THEN
    PRINT "= 4.5.0 yes"
$ELSE
    PRINT "= 4.5.0 no"
$END IF
$IF VERSION = 4.5 THEN
    PRINT "= 4.5 yes"
$ELSE
    PRINT "= 4.5 no"
$END IF
$IF VERSION = 4.5.0-UNKNOWN THEN
    PRINT "= 4.5.0-UNKNOWN yes"
$ELSE
    PRINT "= 4.5.0-UNKNOWN no"
$END IF
$IF VERSION <> 4.5.0 THEN
    PRINT "<> 4.5.0 yes"
$ELSE
    PRINT "<> 4.5.0 no"
$END IF
$IF VERSION <> 4.5 THEN
    PRINT "<> 4.5 yes"
$ELSE
    PRINT "<> 4.5 no"
$END IF
$IF VERSION >< 3.14.1 THEN
    PRINT ">< 3.14.1 yes"
$ELSE
    PRINT ">< 3.14.1 no"
$END IF
$IF VERSION = DEFINED THEN
    PRINT "= DEFINED yes"
$ELSE
    PRINT "= DEFINED no"
$END IF
$IF VERSION = UNDEFINED THEN
    PRINT "= UNDEFINED yes"
$ELSE
    PRINT "= UNDEFINED no"
$END IF
$IF VERSION < 4.5.0 THEN
    PRINT "elseif: first"
$ELSEIF VERSION >= 4.0 THEN
    PRINT "elseif: second"
$ELSE
    PRINT "elseif: else"
$END IF
$IF VERSION>=4.5.0 THEN
    PRINT "no spaces yes"
$ELSE
    PRINT "no spaces no"
$END IF
SYSTEM
