' expect: conformance/errors/dialog_boxfn_six.bas:3: error: Incorrect number of arguments - Reference: _MESSAGEBOX&([title$][, message$][, dialogType$][, iconType$][, defaultButton&])
$CONSOLE:ONLY
x& = _MESSAGEBOX("t", "m", "ok", "info", 1, 2)
SYSTEM
