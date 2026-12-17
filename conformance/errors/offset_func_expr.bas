' expect: conformance/errors/offset_func_expr.bas:4: error: _OFFSET expects the name of a variable/array
$CONSOLE:ONLY
DIM v AS LONG
PRINT _OFFSET(v + 1)
SYSTEM
