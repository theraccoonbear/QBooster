' expect: conformance/errors/dialog_box_udt.bas:7: error: 1st sub argument requires a string
$CONSOLE:ONLY
TYPE u
z AS LONG
END TYPE
DIM v AS u
_MESSAGEBOX v
SYSTEM
