' expect: conformance/errors/dialog_input_udt.bas:7: error: 1st function argument requires a string
$CONSOLE:ONLY
TYPE u
z AS LONG
END TYPE
DIM v AS u
a$ = _INPUTBOX$(v)
SYSTEM
