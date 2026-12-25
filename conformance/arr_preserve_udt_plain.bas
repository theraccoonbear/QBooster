' Probes REDIM _PRESERVE of arrays of a numeric-only TYPE (plain memory copy path): shrink, grow, multi-dimensional (#575)
$CONSOLE:ONLY
TYPE P
    a AS LONG
    b AS DOUBLE
    c AS STRING * 3
    d(1 TO 2) AS INTEGER
END TYPE
REDIM p(1 TO 3) AS P
DIM i AS LONG
FOR i = 1 TO 3: p(i).a = i: p(i).b = i / 8: p(i).c = "x" + LTRIM$(STR$(i)): p(i).d(2) = -i: NEXT
Show p()
REDIM _PRESERVE p(1 TO 5) AS P
Show p()
REDIM _PRESERVE p(1 TO 2) AS P
Show p()
REDIM q(1 TO 2, 1 TO 2) AS P
q(2, 1).a = 21: q(1, 2).a = 12: q(2, 2).c = "qq"
REDIM _PRESERVE q(1 TO 3, 1 TO 2) AS P
FOR i = 1 TO 3: PRINT q(i, 1).a; q(i, 2).a; "["; q(i, 2).c; "]";: NEXT
PRINT
SYSTEM

SUB Show (x() AS P)
    DIM i AS LONG
    PRINT LBOUND(x); UBOUND(x)
    FOR i = LBOUND(x) TO UBOUND(x)
        PRINT i; x(i).a; x(i).b; "["; x(i).c; "]"; x(i).d(1); x(i).d(2)
    NEXT
END SUB
