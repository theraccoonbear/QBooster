' expect: conformance/errors/dialog_save_five.bas:3: error: Incorrect number of arguments - Reference: _SAVEFILEDIALOG$([title$][, defaultPathAndFile$][, filterPatterns$][, singleFilterDescription$])
$CONSOLE:ONLY
a$ = _SAVEFILEDIALOG$("t", "", "", "", 1)
SYSTEM
