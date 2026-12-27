' expect: conformance/errors/field_fixed_string.bas:3: error: Fixed length strings cannot be used in a FIELD statement
$CONSOLE:ONLY
DIM x AS STRING * 5: OPEN "f.tmp" FOR RANDOM AS #1: FIELD #1, 5 AS x
SYSTEM
