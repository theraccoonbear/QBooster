' expect: conformance/errors/unsupported_fn_varptr.bas:4: error: the function VARPTR is not supported
$CONSOLE:ONLY
DIM v AS SINGLE
PRINT VARPTR(v)
SYSTEM
