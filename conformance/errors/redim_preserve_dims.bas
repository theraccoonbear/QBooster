' expect: conformance/errors/redim_preserve_dims.bas:4: error: REDIM A with 2 dimensions; it has 1
$CONSOLE:ONLY
DIM a(2) AS LONG
REDIM _PRESERVE a(2, 3) AS LONG
