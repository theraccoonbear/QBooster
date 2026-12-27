' Probes REDIM _PRESERVE of arrays of a TYPE with variable-length STRING members: shrink, grow, equal size, bounds shifted, with string churn between the REDIM and the reads (#575)
$CONSOLE:ONLY
TYPE Rec
    n AS LONG
    s AS STRING
    t AS STRING
    d AS DOUBLE
END TYPE
REDIM a(1 TO 4) AS Rec
DIM i AS LONG
FOR i = 1 TO 4
    a(i).n = i: a(i).s = "first" + STR$(i): a(i).t = STRING$(i * 3, 96 + i): a(i).d = i / 4
NEXT
Show a()
REDIM _PRESERVE a(1 TO 6) AS Rec
Churn
Show a()
a(6).s = "six": a(5).t = "five-t"
REDIM _PRESERVE a(1 TO 2) AS Rec
Churn
Show a()
REDIM _PRESERVE a(1 TO 2) AS Rec
Churn
Show a()
REDIM _PRESERVE a(1 TO 5) AS Rec
Churn
Show a()
a(5).s = "grown": a(2).s = a(2).s + "+"
REDIM _PRESERVE a(0 TO 3) AS Rec
Churn
Show a()
REDIM _PRESERVE a(10 TO 12) AS Rec
Churn
Show a()
a(12).t = "twelve"
ERASE a
REDIM _PRESERVE a(1 TO 2) AS Rec
Churn
Show a()
REDIM _PRESERVE a(1 TO 1) AS Rec
a(1).s = "alone"
REDIM _PRESERVE a(1 TO 3) AS Rec
Churn
Show a()
SYSTEM

SUB Churn
    DIM t(60) AS STRING
    DIM k AS LONG
    FOR k = 0 TO 60
        t(k) = STRING$(3 + k, 65 + (k MOD 20)) + "churn"
    NEXT
END SUB

SUB Show (x() AS Rec)
    DIM i AS LONG
    PRINT LBOUND(x); UBOUND(x)
    FOR i = LBOUND(x) TO UBOUND(x)
        PRINT i; x(i).n; "["; x(i).s; "]["; x(i).t; "]"; x(i).d
    NEXT
END SUB
