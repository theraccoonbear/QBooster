' expect: conformance/errors/varptr_expr.bas:5: error: Expected reference to a variable/array
$CONSOLE:ONLY
DIM a AS INTEGER, s AS STRING
a = 1
s = VARPTR$(a + 1)
SYSTEM
