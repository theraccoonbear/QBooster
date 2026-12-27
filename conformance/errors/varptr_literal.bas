' expect: conformance/errors/varptr_literal.bas:4: error: Expected reference to a variable/array
$CONSOLE:ONLY
DIM s AS STRING
s = VARPTR$(5)
SYSTEM
