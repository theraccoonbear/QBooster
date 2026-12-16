' expect: conformance/errors/int_literal_huge_narrow.bas:4: error: integer literal 9223372036854775808~% is out of range (not supported yet)
$CONSOLE:ONLY
DIM u AS _UNSIGNED INTEGER
u = 9223372036854775808~%
