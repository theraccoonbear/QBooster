' expect: conformance/errors/varptr_array_numeric.bas:5: error: VARPTR$ only accepts variable-length string arrays
$CONSOLE:ONLY
DIM a(3) AS INTEGER, s AS STRING
a(1) = 1
s = VARPTR$(a(1))
SYSTEM
