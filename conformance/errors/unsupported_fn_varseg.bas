' expect: conformance/errors/unsupported_fn_varseg.bas:4: error: the function VARSEG is not supported
$CONSOLE:ONLY
DIM v AS SINGLE
PRINT VARSEG(v)
SYSTEM
