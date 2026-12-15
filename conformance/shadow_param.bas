' A SUB/FUNCTION parameter named like a module CONST is the parameter, not the CONST
$CONSOLE:ONLY
CONST N = 40
CONST Q% = 7
SUB Show (n AS INTEGER)
    PRINT "sub"; n
    FOR i = 1 TO n
        PRINT i;
    NEXT
    PRINT
END SUB
FUNCTION Twice& (n AS LONG)
    Twice& = n * 2
END FUNCTION
FUNCTION Plus (q%)
    Plus = q% + 1
END FUNCTION
Show 3
PRINT Twice&(5)
PRINT Plus(10)
PRINT N; Q%
SYSTEM
