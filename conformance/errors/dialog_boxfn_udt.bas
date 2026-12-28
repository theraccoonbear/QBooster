' expect: conformance/errors/dialog_boxfn_udt.bas:7: error: User defined types in expressions are invalid
$CONSOLE:ONLY
TYPE u
z AS LONG
END TYPE
DIM v AS u
x& = _MESSAGEBOX("t", "m", "ok", "info", v)
SYSTEM
