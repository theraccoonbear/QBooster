' expect: conformance/errors/read_unsigned.bas:4: error: READ into _UNSIGNED LONG is not supported yet
$CONSOLE:ONLY
DIM u AS _UNSIGNED LONG
READ u
DATA 5
SYSTEM
