' REDIM of a name without bounds declares a variable as DIM does, in both list forms and mixed with arrays
$CONSOLE:ONLY
REDIM provided(10) AS LONG, i AS LONG
REDIM AS INTEGER arr(2), j
provided(10) = 7: i = 8: arr(2) = 9: j = 10
PRINT provided(10); i; arr(2); j
FOR n = 1 TO 3
    REDIM k AS LONG
    REDIM AS INTEGER m
    REDIM _PRESERVE AS LONG w(n), z
    k = k + n: m = m + 1: w(n) = n: z = z + w(n)
    PRINT k; m; z; UBOUND(w)
NEXT
SYSTEM
