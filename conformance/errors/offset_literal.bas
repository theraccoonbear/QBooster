' expect: conformance/errors/offset_literal.bas:4: error: cannot use _OFFSET symbols after numbers
$CONSOLE:ONLY
DIM o AS _OFFSET
o = 5~%&
PRINT o
