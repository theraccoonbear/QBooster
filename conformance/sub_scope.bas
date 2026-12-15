' Scope: DIM in a SUB is local and re-initialised on each call; DIM SHARED is visible in SUBs; unshared module variables are not; EXIT SUB
$CONSOLE:ONLY
DIM SHARED sh AS INTEGER, shs AS STRING
DIM notShared AS INTEGER
notShared = 99
Counter
Counter
Counter
sh = 5
shs = "shared"
ShowShared
PRINT sh; shs
Hidden
PRINT notShared
Leave 1
Leave -1
PRINT Implicit%
PRINT Implicit%
SYSTEM

SUB Counter
    DIM c AS INTEGER, cs AS STRING
    c = c + 1
    cs = cs + "*"
    PRINT c; cs
END SUB

SUB ShowShared
    PRINT sh; shs
    sh = sh + 1
    shs = shs + "!"
END SUB

SUB Hidden
    notShared = 1
    PRINT notShared
END SUB

SUB Leave (n AS INTEGER)
    PRINT "before"
    IF n < 0 THEN EXIT SUB
    PRINT "after"
END SUB

FUNCTION Implicit%
    k = k + 1
    Implicit% = k
END FUNCTION
