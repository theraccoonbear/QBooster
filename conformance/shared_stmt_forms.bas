' SHARED: a name of another type than the module's makes a new module variable; a missing one is made; a local used before SHARED keeps the name; AS against a suffix
$CONSOLE:ONLY
DIM e AS LONG
DIM q AS DOUBLE
DIM s, s$
DIM n AS LONG
DIM w$
e = 5: q = 1.5: s = 2: s$ = "str": n = 7: w$ = "dub"
ShowE
ShowQ
ShowS
MakeZ
ReadZ
LocalFirst
PRINT y
SuffixOnAs
AsOnSuffix
PRINT e; q; n; w$
SYSTEM

SUB ShowE
    SHARED e
    PRINT e
    e = 1.25
END SUB

SUB ShowQ
    SHARED q AS LONG
    PRINT q
    q = 3
END SUB

SUB ShowS
    SHARED s
    PRINT s; s$; "|"
END SUB

SUB MakeZ
    SHARED zz
    zz = 5
END SUB

SUB ReadZ
    SHARED zz
    PRINT zz
    ShowE
END SUB

SUB LocalFirst
    PRINT y
    SHARED y
    y = 3
    PRINT y
END SUB

SUB SuffixOnAs
    SHARED n&
    PRINT n&; n
    n& = 70
END SUB

SUB AsOnSuffix
    SHARED w AS STRING
    PRINT w; w$
    w = w + "!"
END SUB
