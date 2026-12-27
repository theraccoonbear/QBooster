' Probes REDIM _PRESERVE on arrays of STRING * N: kept values, new elements are N zero bytes, shrink, grow, 2-D, suffix array
$CONSOLE:ONLY
REDIM SHARED f(1 TO 3) AS STRING * 4
DIM i AS LONG
f(1) = "ab": f(2) = "cdefgh": f(3) = "z"
Show
REDIM _PRESERVE f(1 TO 5) AS STRING * 4
f(5) = "five"
Show
REDIM _PRESERVE f(1 TO 2) AS STRING * 4
Show
REDIM _PRESERVE f(0 TO 3) AS STRING * 4
Show
REDIM q(1 TO 2, 1 TO 2) AS STRING * 2
q(1, 1) = "a": q(2, 1) = "b": q(1, 2) = "c": q(2, 2) = "d"
REDIM _PRESERVE q(1 TO 3, 1 TO 2) AS STRING * 2
FOR i = 1 TO 3: PRINT "["; q(i, 1); "]["; q(i, 2); "]";: NEXT
PRINT
SYSTEM

SUB Show
    DIM i AS LONG, j AS LONG
    PRINT LBOUND(f); UBOUND(f)
    FOR i = LBOUND(f) TO UBOUND(f)
        PRINT i; "[";
        FOR j = 1 TO 4
            PRINT ASC(f(i), j); 
        NEXT
        PRINT "]"
    NEXT
END SUB
