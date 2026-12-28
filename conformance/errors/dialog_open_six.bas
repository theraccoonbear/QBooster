' expect: conformance/errors/dialog_open_six.bas:3: error: Incorrect number of arguments - Reference: _OPENFILEDIALOG$([title$][, defaultPathAndFile$][, filterPatterns$][, singleFilterDescription$][, allowMultipleSelects&])
$CONSOLE:ONLY
a$ = _OPENFILEDIALOG$("t", "", "", "", 1, 2)
SYSTEM
