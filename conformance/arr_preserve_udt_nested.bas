' Probes REDIM _PRESERVE of arrays of a TYPE holding a nested TYPE with strings, a fixed-length string, a STRING array member and numeric members, with string churn (#575)
$CONSOLE:ONLY
TYPE Inner
    tag AS STRING
    code AS INTEGER
    fx AS STRING * 4
END TYPE
TYPE Mid
    inr AS Inner
    pad AS LONG
END TYPE
TYPE Outer
    id AS LONG
    m AS Mid
    names(1 TO 2) AS STRING
    fixed AS STRING * 6
    vals(1 TO 3) AS SINGLE
    last AS STRING
END TYPE
REDIM o(1 TO 3) AS Outer
DIM i AS LONG
FOR i = 1 TO 3
    o(i).id = i * 100
    o(i).m.inr.tag = "tag" + STR$(i)
    o(i).m.inr.code = -i
    o(i).m.inr.fx = "ab" + LTRIM$(STR$(i))
    o(i).m.pad = i * 7
    o(i).names(1) = "n1-" + STR$(i)
    o(i).names(2) = STRING$(i + 2, 100 + i)
    o(i).fixed = "fix" + STR$(i)
    o(i).vals(2) = i + .5
    o(i).last = "last" + STR$(i)
NEXT
Show o()
REDIM _PRESERVE o(1 TO 5) AS Outer
Churn
Show o()
o(5).last = "five": o(5).m.inr.tag = "t5"
REDIM _PRESERVE o(1 TO 2) AS Outer
Churn
Show o()
REDIM _PRESERVE o(1 TO 4) AS Outer
Churn
Show o()
SYSTEM

SUB Churn
    DIM t(60) AS STRING
    DIM k AS LONG
    FOR k = 0 TO 60
        t(k) = STRING$(3 + k, 65 + (k MOD 20)) + "churn"
    NEXT
END SUB

SUB Show (x() AS Outer)
    DIM i AS LONG
    PRINT LBOUND(x); UBOUND(x)
    FOR i = LBOUND(x) TO UBOUND(x)
        PRINT i; x(i).id; "["; x(i).m.inr.tag; "]"; x(i).m.inr.code; "["; x(i).m.inr.fx; "]"; x(i).m.pad
        PRINT "  ["; x(i).names(1); "]["; x(i).names(2); "]["; x(i).fixed; "]"; x(i).vals(1); x(i).vals(2); x(i).vals(3); "["; x(i).last; "]"
    NEXT
END SUB
