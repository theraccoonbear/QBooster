' expect: conformance/errors/offset_literal_big.bas:4: error: cannot use _OFFSET symbols after numbers
$CONSOLE:ONLY
DIM o AS _UNSIGNED _OFFSET
o = 18446744073709551615~%&
