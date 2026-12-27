' Probes ERASE and REDIM of dynamic and static arrays of a TYPE with STRING members, then reuse with string churn, SWAP of elements and whole-array assignment (#575)
$CONSOLE:ONLY
TYPE Sub1
    t AS STRING
END TYPE
TYPE Rec
    s AS STRING
    n AS LONG
    inr AS Sub1
END TYPE
DIM st(1 TO 3) AS Rec
REDIM dy(1 TO 3) AS Rec
DIM i AS LONG
Fill st(), "st"
Fill dy(), "dy"
Churn
Show st()
Show dy()
SWAP st(1), st(3)
SWAP dy(1), dy(2)
Churn
Show st()
Show dy()
ERASE st
ERASE dy
Churn
Show st()
REDIM dy(1 TO 2) AS Rec
Show dy()
Fill dy(), "again"
Fill st(), "more"
Churn
Show st()
Show dy()
DIM cp(1 TO 3) AS Rec
cp() = st()
Fill st(), "over"
Churn
Show cp()
Show st()
ERASE cp
Churn
Show cp()
SYSTEM

SUB Fill (x() AS Rec, p$)
    DIM i AS LONG
    FOR i = LBOUND(x) TO UBOUND(x)
        x(i).s = p$ + LTRIM$(STR$(i)): x(i).n = i: x(i).inr.t = p$ + "-inner" + LTRIM$(STR$(i))
    NEXT
END SUB

SUB Churn
    DIM t(60) AS STRING
    DIM k AS LONG
    FOR k = 0 TO 60
        t(k) = STRING$(3 + k, 65 + (k MOD 20)) + "churn"
    NEXT
END SUB

SUB Show (x() AS Rec)
    DIM i AS LONG
    FOR i = LBOUND(x) TO UBOUND(x)
        PRINT i; "["; x(i).s; "]"; x(i).n; "["; x(i).inr.t; "]"
    NEXT
    PRINT "--"
END SUB
