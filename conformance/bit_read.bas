' Probes READ and INPUT # into _BIT variables and array elements with values in range
$CONSOLE:ONLY
DIM b3 AS _BIT * 3, ub AS _UNSIGNED _BIT * 2, b AS _BIT
READ b3, ub, b
PRINT b3; ub; b
DIM a(3) AS _BIT * 3
READ a(1), a(2)
PRINT a(1); a(2)
OPEN "bit_read.tmp" FOR OUTPUT AS #1
PRINT #1, "-3, 2, -1"
CLOSE #1
OPEN "bit_read.tmp" FOR INPUT AS #1
INPUT #1, b3, ub, a(3)
CLOSE #1
KILL "bit_read.tmp"
PRINT b3; ub; a(3)
DATA 3, 3, -1, -4, 2
SYSTEM
