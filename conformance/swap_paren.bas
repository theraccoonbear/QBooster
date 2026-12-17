' SWAP of operands written in parentheses: numbers, strings and array elements
$CONSOLE:ONLY
DIM a AS LONG, b AS LONG
a = 1: b = 2: SWAP (a), b: PRINT a; b
a = 1: b = 2: SWAP a, ((b)): PRINT a; b
DIM s AS STRING, t AS STRING
s = "s": t = "t": SWAP (s), (t): PRINT s; t
DIM x(2) AS LONG
x(1) = 5: SWAP (x(1)), a: PRINT x(1); a
SYSTEM
