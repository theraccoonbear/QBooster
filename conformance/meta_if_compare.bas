' $IF comparisons of $LET values and presets: numeric and text order, each operator, DEFINED and UNDEFINED
$CONSOLE:ONLY
$LET N = 10
$LET S = ABC
$LET F = 1.5
$IF N > 9 THEN
    PRINT "N > 9 yes"
$ELSE
    PRINT "N > 9 no"
$END IF
$IF N < 9 THEN
    PRINT "N < 9 yes"
$ELSE
    PRINT "N < 9 no"
$END IF
$IF N >= 10 THEN
    PRINT "N >= 10 yes"
$ELSE
    PRINT "N >= 10 no"
$END IF
$IF N <= 9 THEN
    PRINT "N <= 9 yes"
$ELSE
    PRINT "N <= 9 no"
$END IF
$IF N <> 10 THEN
    PRINT "N <> 10 yes"
$ELSE
    PRINT "N <> 10 no"
$END IF
$IF N <> 11 THEN
    PRINT "N <> 11 yes"
$ELSE
    PRINT "N <> 11 no"
$END IF
$IF N = 10 THEN
    PRINT "N = 10 yes"
$ELSE
    PRINT "N = 10 no"
$END IF
$IF F > 1.25 THEN
    PRINT "F > 1.25 yes"
$ELSE
    PRINT "F > 1.25 no"
$END IF
$IF F < 1.25 THEN
    PRINT "F < 1.25 yes"
$ELSE
    PRINT "F < 1.25 no"
$END IF
$IF S > ABB THEN
    PRINT "S > ABB yes"
$ELSE
    PRINT "S > ABB no"
$END IF
$IF S < ABCD THEN
    PRINT "S < ABCD yes"
$ELSE
    PRINT "S < ABCD no"
$END IF
$IF S >= ABC THEN
    PRINT "S >= ABC yes"
$ELSE
    PRINT "S >= ABC no"
$END IF
$IF S <= AB THEN
    PRINT "S <= AB yes"
$ELSE
    PRINT "S <= AB no"
$END IF
$IF S <> ABC THEN
    PRINT "S <> ABC yes"
$ELSE
    PRINT "S <> ABC no"
$END IF
$IF S >< XYZ THEN
    PRINT "S >< XYZ yes"
$ELSE
    PRINT "S >< XYZ no"
$END IF
$IF N > 9A THEN
    PRINT "N > 9A yes"
$ELSE
    PRINT "N > 9A no"
$END IF
$IF S = DEFINED THEN
    PRINT "S = DEFINED yes"
$ELSE
    PRINT "S = DEFINED no"
$END IF
$IF LINUX = DEFINED THEN
    PRINT "LINUX = DEFINED yes"
$ELSE
    PRINT "LINUX = DEFINED no"
$END IF
$IF NOPE = DEFINED THEN
    PRINT "NOPE = DEFINED yes"
$ELSE
    PRINT "NOPE = DEFINED no"
$END IF
$IF NOPE = UNDEFINED THEN
    PRINT "NOPE = UNDEFINED yes"
$ELSE
    PRINT "NOPE = UNDEFINED no"
$END IF
$IF S = UNDEFINED THEN
    PRINT "S = UNDEFINED yes"
$ELSE
    PRINT "S = UNDEFINED no"
$END IF
$IF NOPE <> 1 THEN
    PRINT "NOPE <> 1 yes"
$ELSE
    PRINT "NOPE <> 1 no"
$END IF
$IF NOPE THEN
    PRINT "NOPE yes"
$ELSE
    PRINT "NOPE no"
$END IF
$IF WIN < 1 THEN
    PRINT "WIN < 1 yes"
$ELSE
    PRINT "WIN < 1 no"
$END IF
$IF LINUX < 0 THEN
    PRINT "LINUX < 0 yes"
$ELSE
    PRINT "LINUX < 0 no"
$END IF
$IF 1 THEN
    PRINT "1 yes"
$ELSE
    PRINT "1 no"
$END IF
$IF 0 THEN
    PRINT "0 yes"
$ELSE
    PRINT "0 no"
$END IF
$LET N = 3
$IF N < 9 THEN
    PRINT "N now < 9 yes"
$ELSE
    PRINT "N now < 9 no"
$END IF
SYSTEM
