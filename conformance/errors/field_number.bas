' expect: conformance/errors/field_number.bas:3: error: type mismatch: FIELD needs a string, got a number
$CONSOLE:ONLY
DIM n AS LONG: OPEN "f.tmp" FOR RANDOM AS #1: FIELD #1, 4 AS n
SYSTEM
