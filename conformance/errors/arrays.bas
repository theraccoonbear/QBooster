' expect: conformance/errors/arrays.bas:4: error: array 'A' has 1 dimension, got 2 subscripts
$CONSOLE:ONLY
DIM a(10) AS INTEGER
a(1, 2) = 3
