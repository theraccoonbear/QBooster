' Probes REDIM _PRESERVE of a shared array of a TYPE with a STRING member, filled in a SUB: shrink, then grow, with string churn between the REDIM and the reads (#575)
$CONSOLE:ONLY
TYPE CF
    nam AS STRING
    argc AS LONG
END TYPE
REDIM SHARED cf(0) AS CF
DIM p AS LONG
setup
PRINT "UBOUND="; UBOUND(cf)
PRINT "find empty:"; findit&("")
PRINT "find SIN:"; findit&("SIN")
churn
p = 7
REDIM _PRESERVE cf(p) AS CF
churn
PRINT "UBOUND="; UBOUND(cf); " nam(3)="; cf(3).nam
dump
SYSTEM

SUB setup
    REDIM cf(100) AS CF
    i = i + 1: cf(i).nam = "PI": cf(i).argc = 1
    i = i + 1: cf(i).nam = "COS": cf(i).argc = 1
    i = i + 1: cf(i).nam = "SIN": cf(i).argc = 1
    REDIM _PRESERVE cf(i) AS CF
END SUB

SUB churn
    DIM t(50) AS STRING
    FOR k = 0 TO 50
        t(k) = STRING$(5 + k, 65 + (k MOD 20)) + "churn"
    NEXT
END SUB

SUB dump
    FOR k = 0 TO UBOUND(cf)
        PRINT k; "["; cf(k).nam; "]"; cf(k).argc
    NEXT
END SUB

FUNCTION findit& (s$)
    FOR k = 1 TO UBOUND(cf)
        IF s$ = cf(k).nam THEN findit& = k: EXIT FUNCTION
    NEXT
END FUNCTION
