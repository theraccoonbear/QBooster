' expect: conformance/errors/varptr_const.bas:5: error: Expected reference to a variable/array
$CONSOLE:ONLY
CONST c = 5
DIM s AS STRING
s = VARPTR$(c)
SYSTEM
