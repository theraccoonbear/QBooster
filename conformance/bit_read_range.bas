' Probes READ into _BIT variables and elements with values out of range: error 6, and the target then reads 0
$CONSOLE:ONLY
ON ERROR GOTO h
DIM b3 AS _BIT * 3, ub AS _UNSIGNED _BIT * 2, a(2) AS _BIT
b3 = 1: ub = 1
READ b3: PRINT b3
READ ub: PRINT ub
READ b3: PRINT b3
READ a(1): PRINT a(1)
READ a(1): PRINT a(1)
SYSTEM
h:
PRINT "error"; ERR
RESUME NEXT
DATA 4, 4, -5, -1, 1
