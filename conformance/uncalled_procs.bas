' SUBs and FUNCTIONs that are never called: with and without parameters, string and numeric results, array parameter; the C compile must print nothing
$CONSOLE:ONLY
PRINT "main"
SYSTEM
SUB NeverNoArgs
    PRINT "a"
END SUB
SUB NeverArgs (a%, s$, d#)
    PRINT a%; s$; d#
END SUB
SUB NeverLocals
    DIM n AS LONG
    DIM q AS STRING
    n = n + 1
    q = "x"
    PRINT n; q
END SUB
SUB NeverArray (v() AS LONG)
    v(0) = 1
END SUB
FUNCTION NeverStr$ (x AS LONG)
    NeverStr$ = "a" + STR$(x)
END FUNCTION
FUNCTION NeverNum# ()
    NeverNum# = 1.5
END FUNCTION
FUNCTION NeverLong& (a&, b&)
    NeverLong& = a& + b&
END FUNCTION
