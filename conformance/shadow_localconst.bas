' A CONST declared inside a SUB named like a module CONST
$CONSOLE:ONLY
CONST N = 40
SUB Show
    CONST N = 5
    PRINT N
END SUB
Show
PRINT N
SYSTEM
