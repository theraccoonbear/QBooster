' expect: conformance/errors/field_no_as.bas:3: error: expected AS, found ','
$CONSOLE:ONLY
OPEN "f.tmp" FOR RANDOM AS #1: FIELD #1, 4, a$
SYSTEM
