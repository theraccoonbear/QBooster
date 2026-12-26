' expect: conformance/errors/varptr_string_expr.bas:5: error: Expected reference to a variable/array
$CONSOLE:ONLY
DIM a AS STRING, s AS STRING
a = "x"
s = VARPTR$(a + "y")
SYSTEM
