' expect: conformance/errors/varptr_array_fixed.bas:4: error: VARPTR$ only accepts variable-length string arrays
$CONSOLE:ONLY
DIM a(3) AS STRING * 4, s AS STRING
s = VARPTR$(a(1))
SYSTEM
