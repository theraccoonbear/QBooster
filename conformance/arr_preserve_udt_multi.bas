' Probes REDIM _PRESERVE of 2-D and 3-D arrays of a TYPE with a STRING member: elements move in memory order when a lower dimension changes, with string churn (#575)
$CONSOLE:ONLY
TYPE Cell
    s AS STRING
    v AS LONG
END TYPE
REDIM m(1 TO 2, 1 TO 3) AS Cell
DIM i AS LONG, j AS LONG
FOR i = 1 TO 2
    FOR j = 1 TO 3
        m(i, j).s = "c" + LTRIM$(STR$(i)) + LTRIM$(STR$(j)): m(i, j).v = i * 10 + j
    NEXT
NEXT
Show m()
REDIM _PRESERVE m(1 TO 2, 1 TO 4) AS Cell
Churn
Show m()
REDIM _PRESERVE m(1 TO 3, 1 TO 4) AS Cell
Churn
Show m()
REDIM _PRESERVE m(1 TO 2, 1 TO 4) AS Cell
Churn
Show m()
REDIM _PRESERVE m(1 TO 1, 1 TO 4) AS Cell
Churn
Show m()
REDIM _PRESERVE m(0 TO 2, 0 TO 2) AS Cell
Churn
Show m()
REDIM _PRESERVE m(5 TO 6, 7 TO 9) AS Cell
Churn
Show m()
REDIM _PRESERVE m(1 TO 4, 1 TO 4) AS Cell
Churn
Show m()
REDIM c(1 TO 2, 1 TO 2, 1 TO 2) AS Cell
DIM k AS LONG
FOR i = 1 TO 2: FOR j = 1 TO 2: FOR k = 1 TO 2
    c(i, j, k).s = "x" + LTRIM$(STR$(i * 100 + j * 10 + k)): c(i, j, k).v = i * 100 + j * 10 + k
NEXT: NEXT: NEXT
REDIM _PRESERVE c(1 TO 2, 1 TO 3, 1 TO 2) AS Cell
Churn
FOR k = 1 TO 2: FOR j = 1 TO 3: FOR i = 1 TO 2
    PRINT "["; c(i, j, k).s; "]"; c(i, j, k).v;
NEXT: NEXT: NEXT
PRINT
SYSTEM

SUB Churn
    DIM t(60) AS STRING
    DIM k AS LONG
    FOR k = 0 TO 60
        t(k) = STRING$(3 + k, 65 + (k MOD 20)) + "churn"
    NEXT
END SUB

SUB Show (x() AS Cell)
    DIM i AS LONG, j AS LONG
    FOR i = LBOUND(x, 1) TO UBOUND(x, 1)
        FOR j = LBOUND(x, 2) TO UBOUND(x, 2)
            PRINT "["; x(i, j).s; "]"; x(i, j).v;
        NEXT
        PRINT
    NEXT
    PRINT "--"
END SUB
