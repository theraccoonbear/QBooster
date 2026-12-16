' expect: conformance/errors/getput_field.bas:4: error: GET without a variable (FIELD records) is not supported
$CONSOLE:ONLY
OPEN "x" FOR RANDOM AS #1
GET #1, 2
